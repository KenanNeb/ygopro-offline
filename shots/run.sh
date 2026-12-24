#!/bin/bash
# run.sh <tree> <label> <language>
cd "$1"; label=$2; lang=$3; out=$GITHUB_WORKSPACE/out; mkdir -p $out
cp $GITHUB_WORKSPACE/single/shot_*.lua single/
/usr/bin/python3 $GITHUB_WORKSPACE/shots/pics.py . 
sed -e "s/use_d3d = 1/use_d3d = 0/;s/enable_sound = 1/enable_sound = 0/;s/enable_music = 1/enable_music = 0/;s/antialias = 2/antialias = 0/" dist-files/system.conf > system.conf
echo "language = $lang" >> system.conf
bin=$(find bin/release -maxdepth 2 -iname ygopro -type f | head -1)
for scene in $(cut -d' ' -f1 $GITHUB_WORKSPACE/shots/steps.txt | uniq); do
  "$bin" -s shot_$scene.lua > $out/$label-$scene.log 2>&1 &
  pid=$!
  grep "^$scene " $GITHUB_WORKSPACE/shots/steps.txt | while read -r _ cmd a b c; do
    case $cmd in
      wait) sleep $a;;
      move) xdotool mousemove $a $b; sleep 0.5;;
      click) xdotool mousemove $a $b; sleep 0.6; xdotool mousedown 1; sleep 0.15; xdotool mouseup 1; sleep ${c:-1.2};;
      shot) import -window root -quality 60 $out/$label-$scene-$a.jpg;;
    esac
  done
  kill $pid; wait $pid 2>/dev/null
  tail -c 600 $out/$label-$scene.log
done
