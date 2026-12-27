// swiftc PingMo/Nearby.swift Tests/NearbyCheck.swift -o /tmp/NearbyCheck
// /tmp/NearbyCheck                 # Bonjour and TCP
// /tmp/NearbyCheck ws://127.0.0.1:8787   # also test a running WebSocket relay
import Foundation

@main
enum NearbyCheck {
    static func main() {
        run(nil)
        if let arg = CommandLine.arguments.dropFirst().first, let url = URL(string: arg) { run(url) }
    }

    static func run(_ relay: URL?) {
        let host = Nearby()
        let guests = (0..<8).map { _ in Nearby() }
        var connections: [Int] = []
        var departures: [Int] = []
        var closed: [Int] = []
        var guestInbox = Array(repeating: [Data](), count: guests.count)
        var hostInbox: [Int: [Data]] = [:]
        let greeting = Data(repeating: 49, count: 200_000)
        let packets = (0..<80).map { n in
            Data("{\"control\":{\"tilt\":[0,0],\"impulse\":[0,0.\(n)]}}".utf8)
        }

        func wait(_ description: String, until ready: () -> Bool) {
            let end = Date(timeIntervalSinceNow: 15)
            while !ready(), Date() < end {
                RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.01))
            }
            guard ready() else {
                print("Timed out:", description, "host", host.status, host.peers)
                for guest in guests { print("Guest", guest.localID, guest.status, guest.peers) }
                exit(1)
            }
        }
        func create(match: Bool = false) {
            if let relay { host.online(relay, code: nil, match: match) }
            else { host.host() }
            wait("create room") { host.localID == 0 && !host.roomName.isEmpty }
            precondition(!host.connected && host.hosting && host.peers.isEmpty)
        }
        func join(_ guest: Nearby, match: Bool = false) {
            if let relay { guest.online(relay, code: host.roomName, match: match) }
            else {
                guest.browse()
                wait("discovery") { guest.rooms.contains(host.roomName) }
                guest.join(host.roomName)
            }
        }
        host.onConnect = { [weak host] id in
            guard let host else { return }
            precondition(Thread.isMainThread && host.hosting && host.connected)
            precondition(host.localID == 0 && host.peers.contains(id))
            connections.append(id)
            host.send(greeting, to: id)
        }
        host.onData = { id, data in
            precondition(Thread.isMainThread && (1...7).contains(id))
            hostInbox[id, default: []].append(data)
        }
        host.onDisconnect = { id in
            precondition(Thread.isMainThread)
            departures.append(id)
        }
        for (i, guest) in guests.enumerated() {
            guest.onConnect = { [weak guest] id in
                guard let guest else { return }
                precondition(Thread.isMainThread && !guest.hosting && guest.connected)
                precondition((1...7).contains(guest.localID) && id == 0 && guest.peers == [0])
                packets.forEach { guest.send($0) }
            }
            guest.onData = { id, data in
                precondition(Thread.isMainThread && id == 0)
                guestInbox[i].append(data)
            }
            guest.onDisconnect = { id in
                precondition(Thread.isMainThread && id == 0)
                closed.append(i)
            }
        }

        // Switch modes before queued callbacks arrive. Fill all seven guest seats.
        host.browse()
        create()
        for guest in guests.prefix(7) { join(guest) }
        wait("8 players and ordered frames") {
            host.peers == Array(1...7) && guestInbox.prefix(7).allSatisfy { $0 == [greeting] }
                && (1...7).allSatisfy { hostInbox[$0] == packets }
        }
        precondition(connections.sorted() == Array(1...7))
        precondition(Set(guests.prefix(7).map(\.localID)) == Set(1...7))
        join(guests[7])
        wait("full room") { guests[7].status.contains("满") && !guests[7].connected }

        // Disconnect a single player, then fill that seat without disturbing others.
        let freed = guests[3].localID
        guests[3].stop()
        wait("partial departure") { departures == [freed] && host.connected && host.peers.count == 6 }
        precondition(closed.isEmpty)
        hostInbox[freed] = []
        join(guests[7])
        wait("seat reuse") {
            guests[7].localID == freed && guestInbox[7] == [greeting] && hostInbox[freed] == packets
        }
        host.lock()
        wait("latency measured") { host.latency != nil && guests[2].latency != nil }
        let original = guests[2].localID
        let pending = Data("{\"pause\":{\"_0\":true}}".utf8)
        var outage = false
        guests[2].onRecovery = { id, lost in
            if lost && !outage {
                outage = true
                guests[2].send(pending)
            }
        }
        guests[2].interruptTransport()
        wait("resume guest, seat and pending message") {
            outage && !guests[2].recovering && !host.recovering && hostInbox[original] == packets + [pending]
        }
        precondition(guests[2].localID == original && departures.count == 1 && connections.count == 8)
        if relay != nil {
            var hostingOutage = false
            host.onRecovery = { _, lost in hostingOutage = hostingOutage || lost }
            host.interruptTransport()
            wait("resume host") { hostingOutage && !host.recovering && host.peers.count == 7 }
        }
        guests[1].stop()
        wait("departure after lock") { departures.count == 2 && host.peers.count == 6 }
        if relay != nil {
            join(guests[1])
            wait("late join rejected") { guests[1].status.contains("开始") }
        } else {
            guests[1].browse()
            wait("room removed") { !guests[1].rooms.contains(host.roomName) }
        }
        let remaining = [0, 2, 4, 5, 6, 7]
        host.send(Data([11]))
        wait("broadcast") { remaining.allSatisfy { guestInbox[$0] == [greeting, Data([11])] } }
        host.stop()
        wait("host closure") { closed.sorted() == remaining }
        precondition(departures.count == 2)
        guests.forEach { $0.stop() }

        // Reuse both objects and callbacks. For online play also test the quick queue.
        hostInbox = [:]
        guestInbox[0] = []
        create(match: true)
        join(guests[0], match: true)
        wait("restart") { guestInbox[0] == [greeting] && hostInbox[1] == packets }
        precondition(host.roomName == guests[0].roomName)
        guests[0].stop()
        wait("last guest departure") { !host.connected && departures.count == 3 }
        host.stop()
        print(relay == nil ? "Bonjour/TCP passed" : "WebSocket passed",
              "8 seats, directed packets, broadcast, disconnect, replacement, lock and restart")
    }
}
