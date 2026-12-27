#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
dir="$(mktemp -d)"
trap 'rm -rf "$dir"' EXIT
check() {
  local name="$1"
  shift
  swiftc -O "$@" "Tests/${name}Check.swift" -o "$dir/$name"
  "$dir/$name"
}
check Physics PingMo/Physics.swift
check City PingMo/Language.swift PingMo/Physics.swift PingMo/City.swift
check Expedition PingMo/Language.swift PingMo/Physics.swift PingMo/City.swift PingMo/Expedition.swift
check Treasure PingMo/Treasures.swift
check Atelier PingMo/Treasures.swift
check Motion PingMo/MotionFeedback.swift PingMo/GameSounds.swift PingMo/TrainingCourse.swift
check Nearby PingMo/Nearby.swift
check Link PingMo/Language.swift PingMo/Treasures.swift PingMo/Expedition.swift PingMo/City.swift PingMo/Physics.swift PingMo/Link.swift
check Journey PingMo/Language.swift PingMo/Physics.swift PingMo/City.swift PingMo/Expedition.swift PingMo/Journey.swift PingMo/PlayStats.swift
check Rush PingMo/Language.swift PingMo/Physics.swift PingMo/City.swift PingMo/Expedition.swift PingMo/Rush.swift
check Personality PingMo/Language.swift PingMo/Treasures.swift PingMo/BeastArt.swift PingMo/Personality.swift
