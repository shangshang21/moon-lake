extends RefCounted
## 界面字体：优先用像素中文字体（缝合像素 12px，放在 village/fonts/ 下）；
## 还没装的时候退回系统黑体并关掉抗锯齿，保证至少是一格一格的。

const PIXEL_FONT := "res://village/fonts/fusion-pixel-12px-proportional-zh_hans.otf.woff2"
const SIZE := 12

static var _font: Font


static func main() -> Font:
	if _font:
		return _font
	if ResourceLoader.exists(PIXEL_FONT):
		var f: FontFile = load(PIXEL_FONT)
		f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		f.hinting = TextServer.HINTING_NONE
		f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		_font = f
	else:
		var s := SystemFont.new()
		s.font_names = PackedStringArray(["Hiragino Sans GB", "PingFang SC", "Microsoft YaHei", "Noto Sans CJK SC"])
		s.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		s.hinting = TextServer.HINTING_NORMAL
		s.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		_font = s
	return _font


static func label(text: String, color := Color("3a2e2b"), size := SIZE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", main())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("line_spacing", 2)
	return l
