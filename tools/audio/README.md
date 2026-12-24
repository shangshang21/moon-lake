# 声音是怎么来的

- `tune_lake.py`：夜里的《月见湖》和白天的《晾衣绳》。曲子是原创，写成 `tune_night.json`、`tune_day.json` 两份谱子，再用下面这些真乐器的录音弹出来，导出成 `village/audio/bgm_night.ogg`、`bgm_day.ogg`。
- `bgm.py`：同样两条旋律最早的版本，全部由代码合成，现在不用了，留着对照。
- `sfx.py`：所有音效，全部由代码合成。
- `tune_shop.py`：村口小馆子的《坐，别站着》。曲子是原创，写成 `tune_shop.json` 这份谱子，做法同上，导出成 `village/audio/bgm_shop.ogg`。

| 乐器 | 录音作者 | 许可 | 来源 |
|---|---|---|---|
| 三角钢琴 | Alexander Holm，Salamander Grand Piano V3 | CC BY 3.0 | https://github.com/sfzinstruments/SalamanderGrandPiano |
| 加弱音器的小号 | Versilian Studios，VSCO 2 CE | CC0 1.0 | https://github.com/sgossner/VSCO-2-CE |
| 长笛 | Versilian Studios，VSCO 2 CE | CC0 1.0 | https://github.com/sgossner/VSCO-2-CE |
| 电吉他（干净音色） | Karoryfer Samples，Emilyguitar | CC0 1.0 | https://github.com/sfzinstruments/karoryfer.emilyguitar |
| 低音提琴 | Karoryfer Samples，Sneakybass | CC0 1.0 | https://github.com/sfzinstruments/karoryfer.sneakybass |
| 鼓刷 | Karoryfer Samples，Swirly Drums | CC0 1.0 | https://github.com/sfzinstruments/karoryfer.swirly-drums |

CC BY 3.0 的全文： https://creativecommons.org/licenses/by/3.0/

改动：重新演奏、调过音量和音色、混音。
