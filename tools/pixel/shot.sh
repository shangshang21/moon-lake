#!/bin/zsh
# 用法：tools/pixel/shot.sh 输出.png [额外参数...]   例：--hour=21 --wait=90
# 先导入资源，再开窗口跑一次，截原生 640×360 画面后自动退出；同时存一张 2 倍放大的预览。
G="/Applications/Godot 4.7.2.app/Contents/MacOS/Godot"
ROOT=${0:A:h:h:h}
OUT=$1; shift
cd $ROOT
"$G" --headless --path . --import > /tmp/claude-501/import.log 2>&1
"$G" --path . -- --shot=$OUT "$@" > /tmp/claude-501/run.log 2>&1 &
P=$!; for i in $(seq 1 60); do sleep 1; kill -0 $P 2>/dev/null || break; done; kill $P 2>/dev/null
grep -E "SHOT|ERROR|error|Parse" /tmp/claude-501/run.log | head -20
python3 -c "
from PIL import Image;import sys
im=Image.open('$OUT');im.resize((im.width*2,im.height*2),Image.NEAREST).save('$OUT'.replace('.png','@2x.png'))" 2>/dev/null
