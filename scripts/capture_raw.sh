#!/bin/zsh
# 스크린샷 원본을 찍는다. 실행 인자 -tab · -open 으로 화면을 바로 연다.
# 사용법: scripts/capture_raw.sh <시뮬레이터 UDID> <.app 경로>
# 결과: docs/screenshots/raw/iphone/<언어>/NN-*.png. 하나라도 못 찍으면 끝 코드 1.
set -u
UDID=$1 APP=$2
ROOT=${0:A:h:h}
ID=com.leeo.haeru
FAILED=0

xcrun simctl uninstall $UDID $ID 2>/dev/null
xcrun simctl install $UDID "$APP" || exit 1
xcrun simctl status_bar $UDID override --time 9:41 --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularBars 4

shot() { # 이름 [실행 인자...]
  local out=$ROOT/docs/screenshots/raw/iphone/$L/$1.png; shift
  mkdir -p ${out:h}; rm -f $out
  xcrun simctl launch --terminate-running-process $UDID $ID -AppleLanguages "($L)" -acceptedNotice YES "$@" >/dev/null && sleep 5
  xcrun simctl io $UDID screenshot $out >/dev/null 2>&1
  [[ -s $out ]] || { echo "못 찍음: $out"; FAILED=1; }
}

for L in ko en; do
  shot 01-leave -open night
  shot 02-week -open week
  shot 03-now
  shot 04-rules -tab 1
  shot 05-stations -open stations
done
exit $FAILED
