extends RefCounted
## 什么时候下雪。看的是玩家那边真实的日期：
## 平安夜到新年头三天一定下；冬天别的日子，三天里大约有一天下。
## 测试：--snow 一定下，--snow=0 一定不下；网页地址后面加 ?snow=1 或 ?snow=0 也行。


static func snowy(qa: Dictionary) -> bool:
	if qa.has("snow"):
		return String(str(qa["snow"])) != "0"
	if OS.has_feature("web"):
		var q = JavaScriptBridge.eval("new URLSearchParams(location.search).get('snow')||''", true)
		if q != null and String(q) != "":
			return String(q) != "0"
	if qa.has("date"):                                    # 指定了日子，就按那一天算
		var md := String(qa["date"]).split("-")
		return snow_day({"month": int(md[0]), "day": int(md[1])})
	return snow_day(Time.get_date_dict_from_system())


static func snow_day(d: Dictionary) -> bool:
	var m: int = d["month"]
	var day: int = d["day"]
	if (m == 12 and day >= 24) or (m == 1 and day <= 3):
		return true
	if (m == 12 and day >= 10) or m == 1 or m == 2:
		return (day * 7 + m * 5) % 3 == 0
	return false
