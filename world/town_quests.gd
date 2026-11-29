extends Node

const PEOPLE := {
	"Pungjin": ["风振","赫顿街区"],
	"Grandis": ["歌兰蒂斯","赫顿街区"],
	"Kanna": ["卡妮娜","赫顿街区"],
	"Herald": ["街头布告员","赫顿街区"],
	"Sinda": ["辛达","工匠广场"],
	"Norton": ["诺顿","工匠广场"],
	"Leatherworker": ["皮具学徒","工匠广场"],
	"Lampmaker": ["灯匠柳伯","灯市长街"],
	"Florist": ["花贩米娅","灯市长街"],
	"Draper": ["绸商哈桑","灯市长街"],
	"Baker": ["烤饼婆婆","灯市长街"],
	"Storyteller": ["说书人闻舟","灯市长街"],
	"Captain": ["老船长罗恩","潮汐码头"],
	"Navigator": ["领航员伊娜","潮汐码头"],
	"Rigger": ["缆工阿嵩","潮汐码头"],
	"Diver": ["潜水员铜铃","潮汐码头"],
}
const JOBS := {
	"forest_practice": {"giver":"Pungjin","title":"拳脚开路","brief":"练武场里的木桩不会变招。到林地去，记住对手出手前的姿势。",
		"objective":"在翠影林地击败 6 名敌人","event":"kill:0","count":6,"gold":65,"potions":1,"previous":""},
	"tower_trial": {"giver":"Pungjin","title":"第二层的钟声","brief":"听说塔里的第一位守门人站在第二层。去接他一招，再回来讲给我听。",
		"objective":"清除无尽之塔第 2 层","event":"floor:2","count":1,"gold":145,"potions":2,"previous":"forest_practice"},
	"camp_rounds": {"giver":"Grandis","title":"林间巡诊","brief":"林地营地的火有两天没见到了。请你去看看营地还在不在。",
		"objective":"抵达翠影林地的溪边营地","event":"room:0:3","count":1,"gold":65,"potions":2,"previous":""},
	"fiend_seal": {"giver":"Grandis","title":"裂隙的来信","brief":"巡诊的人看见一根发亮的柱子。打破封印，我们才能知道裂隙开在何处。",
		"objective":"在任意地下城击碎一座深渊封印柱","event":"seal","count":1,"gold":125,"potions":2,"previous":"camp_rounds"},
	"bread_order": {"giver":"Kanna","title":"明早的订单","brief":"替我跟灯市的烤饼婆婆说一声，明早那篮饼要多撒一点芝麻。",
		"objective":"去灯市长街与烤饼婆婆交谈","event":"talk:Baker","count":1,"gold":45,"potions":1,"previous":""},
	"safe_road": {"giver":"Kanna","title":"送货的小路","brief":"去林地的车夫又折回来了。能替我的第一趟送货车开条道吗？",
		"objective":"通关翠影林地","event":"clear:0","count":1,"gold":110,"potions":2,"previous":"bread_order"},
	"port_news": {"giver":"Herald","title":"末班船的消息","brief":"告示上的船期让雨打糊了。帮我向码头的船长核实一下。",
		"objective":"去潮汐码头与老船长罗恩交谈","event":"talk:Captain","count":1,"gold":45,"potions":1,"previous":""},
	"star_report": {"giver":"Herald","title":"从星陨回廊归来","brief":"星陨回廊的消息有三个版本。告示上只登亲眼见过的人带回的消息。",
		"objective":"通关星陨回廊","event":"clear:3","count":1,"gold":140,"potions":2,"previous":"port_news"},
	"forge_guard": {"giver":"Sinda","title":"熔炉停工","brief":"炉火守卫堵住了运矿车。扫清一段路，我才好收这批铁。",
		"objective":"在余烬熔炉击败 8 名敌人","event":"kill:1","count":8,"gold":85,"potions":1,"previous":""},
	"forge_shift": {"giver":"Sinda","title":"让铁水重新流动","brief":"矿车回来了，但那头机械牛还守着炉心。跟它做个了断吧。",
		"objective":"通关余烬熔炉","event":"clear:1","count":1,"gold":155,"potions":2,"previous":"forge_guard"},
	"pump_survey": {"giver":"Norton","title":"石闸水样","brief":"药瓶里的水沉着铁屑。去水道的泵房看看，铁屑是不是从那里来的。",
		"objective":"抵达沉钟水道的石闸泵房","event":"room:2:1","count":1,"gold":70,"potions":1,"previous":""},
	"abyss_fiend": {"giver":"Norton","title":"深渊活性反应","brief":"那团紫光会在封印碎裂后凝成人形。只有它倒下，仪表才读得准。",
		"objective":"击败一只从深渊封印中出现的深渊裂爪","event":"fiend","count":1,"gold":160,"potions":2,"previous":"pump_survey"},
	"cloth_trade": {"giver":"Leatherworker","title":"新护腕的衬里","brief":"老布商答应留一截软绸。替我问问，他挑的是哪一种。",
		"objective":"去灯市长街与绸商哈桑交谈","event":"talk:Draper","count":1,"gold":50,"potions":1,"previous":""},
	"workshop_test": {"giver":"Leatherworker","title":"比缝线还细","brief":"我的线总在受力时断。听说人偶工坊的绊索能绊倒铁偶，我想知道诀窍。",
		"objective":"在人偶玄关完成「借线制偶」悬赏","event":"bounty:6","count":1,"gold":130,"potions":2,"previous":"cloth_trade"},
	"star_lens": {"giver":"Lampmaker","title":"借一束星光","brief":"灯罩起了雾。星盘中枢的光最干净，去那里替我看一眼透镜的颜色。",
		"objective":"抵达星陨回廊的星盘中枢","event":"room:3:2","count":1,"gold":65,"potions":1,"previous":""},
	"star_shard": {"giver":"Lampmaker","title":"碎光入灯","brief":"月晶碎开的那一下最亮。用碎片击中敌人，我就知道这光能不能穿透灯罩。",
		"objective":"在星陨回廊完成月晶碎击悬赏","event":"bounty:3","count":1,"gold":135,"potions":2,"previous":"star_lens"},
	"herbal_letter": {"giver":"Florist","title":"给牧师的花签","brief":"这张花签夹着两片止血草。请交给赫顿街区那位捧书的牧师。",
		"objective":"去赫顿街区与歌兰蒂斯交谈","event":"talk:Grandis","count":1,"gold":45,"potions":1,"previous":""},
	"quiet_garden": {"giver":"Florist","title":"静潮水庭的花","brief":"花市的睡莲都不开了。帮我看看圣殿水庭里的那一池，可还见得到光？",
		"objective":"抵达潮心圣殿的静潮水庭","event":"room:5:2","count":1,"gold":90,"potions":2,"previous":"herbal_letter"},
	"sail_measure": {"giver":"Draper","title":"新帆的尺寸","brief":"这匹布该裁多宽？替我问码头的缆工，他最清楚横桁有多长。",
		"objective":"去潮汐码头与缆工阿嵩交谈","event":"talk:Rigger","count":1,"gold":45,"potions":1,"previous":""},
	"canvas_run": {"giver":"Draper","title":"送帆过鲸背","brief":"新帆做好了。风港栈道还有教团巡逻，帮我把这段路打通。",
		"objective":"在鲸背风港击败 8 名敌人","event":"kill:4","count":8,"gold":90,"potions":2,"previous":"sail_measure"},
	"warm_delivery": {"giver":"Baker","title":"趁热捎句话","brief":"卡妮娜的那一炉刚好。告诉她趁热来取，篮底得垫块布。",
		"objective":"去赫顿街区与卡妮娜交谈","event":"talk:Kanna","count":1,"gold":45,"potions":1,"previous":""},
	"miners_lunch": {"giver":"Baker","title":"换班前的午饭","brief":"矿工们换班都在驿站等。去炉底找着驿站，看看下次该往哪边送饼。",
		"objective":"抵达余烬熔炉的矿工驿站","event":"room:1:4","count":1,"gold":85,"potions":2,"previous":"warm_delivery"},
	"silent_stage": {"giver":"Storyteller","title":"提线人的后台","brief":"都说人偶自己会动。去那间藏室看一眼，我得给这段故事找个开头。",
		"objective":"抵达人偶玄关的静偶藏室","event":"room:6:2","count":1,"gold":75,"potions":1,"previous":""},
	"curtain_call": {"giver":"Storyteller","title":"最后一根线","brief":"开头有了。铁偶王倒下的时候，台上的线到底是谁在拉？",
		"objective":"通关人偶玄关","event":"clear:6","count":1,"gold":145,"potions":2,"previous":"silent_stage"},
	"anchor_watch": {"giver":"Captain","title":"抛锚处的补给","brief":"锚链该换了。先去云锚驿站看看备用链还在不在。",
		"objective":"抵达鲸背风港的云锚驿站","event":"room:4:2","count":1,"gold":70,"potions":1,"previous":""},
	"harbor_route": {"giver":"Captain","title":"重开风港航路","brief":"补给妥了。现在只差祭台上的守锚人，打通航路，我就开船。",
		"objective":"通关鲸背风港","event":"clear:4","count":1,"gold":145,"potions":2,"previous":"anchor_watch"},
	"coral_chart": {"giver":"Navigator","title":"珊瑚经堂的转角","brief":"这张图的北边空了一角。去经堂看看拱门到底朝哪边开。",
		"objective":"抵达潮心圣殿的珊瑚经堂","event":"room:5:1","count":1,"gold":70,"potions":1,"previous":""},
	"tide_sound": {"giver":"Navigator","title":"听见鲸心","brief":"顺着你标出的拱门往里走。听见心跳的地方，就是这张图的尽头。",
		"objective":"通关潮心圣殿","event":"clear:5","count":1,"gold":150,"potions":2,"previous":"coral_chart"},
	"twine_order": {"giver":"Rigger","title":"结实的护手","brief":"绳子磨穿了手套。帮我跟工匠广场的皮具学徒订一副。",
		"objective":"去工匠广场与皮具学徒交谈","event":"talk:Leatherworker","count":1,"gold":50,"potions":1,"previous":""},
	"snare_lesson": {"giver":"Rigger","title":"猎手的绳结","brief":"听说林地的猎手专靠一根绳索困敌。让敌人自己踩一次，我想学那个结。",
		"objective":"在翠影林地完成借索擒敌悬赏","event":"bounty:0","count":1,"gold":130,"potions":2,"previous":"twine_order"},
	"drain_descent": {"giver":"Diver","title":"水下敲击声","brief":"铜盔里听见三下敲击，是从沉钟水道传来的。去清掉挡路的东西。",
		"objective":"在沉钟水道击败 7 名敌人","event":"kill:2","count":7,"gold":80,"potions":1,"previous":""},
	"bell_silence": {"giver":"Diver","title":"沉钟止鸣","brief":"不是求救信号，是锈钟守卫。替我让那口钟安静下来。",
		"objective":"通关沉钟水道","event":"clear:2","count":1,"gold":135,"potions":2,"previous":"drain_descent"},
}

# Missing entries are available but unaccepted. The value counts objectives and
# one final step records delivery, so progress and payment use the same save.
const SECTION := "town_commissions"
const REPLIES := {
	"Baker":"多撒芝麻，我记下了。告诉卡妮娜，明早来取。",
	"Captain":"雨再大也照常开船。回去让布告员把船期贴上。",
	"Draper":"护腕里衬要用细纹软绸，我给学徒留好了。",
	"Grandis":"是米娅托你带来的花签吧？这两片草药正好用得上。",
	"Rigger":"新帆照旧帆裁，右舷多留一掌。替我转告哈桑。",
	"Kanna":"饼出炉啦？我这就垫好篮子。替我谢谢婆婆。",
	"Leatherworker":"阿嵩的护手我接了，虎口再给他多缝一层皮。",
}
signal changed
signal objective_met(id: String)

func progress(id: String) -> int:
	var value: Variant = Journey.records.get_value(SECTION,id,-1)
	return clampi(value,-1,JOBS[id].count+1) if value is int else -1

func unlocked(id: String) -> bool:
	var previous: String = JOBS[id].previous
	return previous.is_empty() or progress(previous) > JOBS[previous].count

func status(id: String) -> String:
	var p := progress(id)
	if p < 0: return "可接取" if unlocked(id) else "未解锁"
	if p < JOBS[id].count: return "进行中"
	return "可交付" if p == JOBS[id].count else "已完成"

func record_event(event: String) -> bool:
	var updated := false
	for id: String in JOBS:
		var job: Dictionary = JOBS[id]
		if job.event != event: continue
		var p := progress(id)
		if p < 0 or p >= job.count: continue
		Journey.records.set_value(SECTION,id,p+1)
		if p+1 == job.count: objective_met.emit(id)
		updated = true
	if updated:
		Journey._save_progress()
		changed.emit()
	return updated

func transact(id: String, giver: String) -> Error:
	if not JOBS.has(id) or JOBS[id].giver != giver or not unlocked(id): return ERR_UNAVAILABLE
	var job: Dictionary = JOBS[id]
	var old := progress(id)
	if old != -1 and old != job.count: return ERR_UNAVAILABLE
	var balance := Journey.gold
	var stock := Journey.potions
	if old == job.count:
		Journey.records.set_value("wallet","gold",balance+job.gold)
		Journey.records.set_value("inventory","recovery_potion",stock+job.potions)
	Journey.records.set_value(SECTION,id,old+1)
	var error := Journey._save_progress()
	if error != OK:
		Journey.records.set_value(SECTION,id,old)
		if old == job.count:
			Journey.records.set_value("wallet","gold",balance)
			Journey.records.set_value("inventory","recovery_potion",stock)
	else:
		changed.emit()
	return error
