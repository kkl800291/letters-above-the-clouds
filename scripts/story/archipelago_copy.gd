extends RefCounted
## Authoritative narrative & UI copy for the expanded Cloud Mail Archipelago,
## Airship flight, and Cloud-Gate departure transition.
## Authored following docs/WRITING.md.

const ISLANDS := {
	"lighthouse": {
		"place": "晴汐灯塔岛",
		"prompt": "看灯塔前的信",
		"title": "灯塔门前的信",
		"body": "我上塔顶擦大灯罩去了，爬上爬下腿脚慢，怕你靠岸时没赶下来迎你，先把信留在门边了。\n\n这阵子每次擦玻璃，我都忍不住往白帆邮局那边望，就盼着早点看见白云号钻出云层。这边风急，你能稳稳当当停靠过来，开船的手艺真长进了不少，歇够了再起飞啊。",
		"signature": "老守塔人",
		"stamp_title": "晴汐航灯",
	},
	"terraces": {
		"place": "金穗梯田岛",
		"prompt": "看田边的留信",
		"title": "田埂边的留信",
		"body": "我去上头调水车的木闸板了，满脚泥巴没法在码头干等着，留张字先跟你打个招呼。\n\n好些日子没见白云号飞过来，前阵子光有闲云飘过梯田，总觉得少了点热闹。我就爱看你那艘白胖飞艇的影子一层层掠过麦浪，连水车转着都更有劲了，不用急着走，多逛两圈啊！",
		"signature": "农家阿叔",
		"stamp_title": "金穗水车",
	},
	"hotspring": {
		"place": "云雾温泉岛",
		"prompt": "看汤屋前的信",
		"title": "老板娘的留信",
		"body": "汤屋正换新竹席，门先关着，我去后院添把柴火，留张话迎迎你。\n\n高空开飞艇风最吹脸了，每次想起来我都惦记你会不会冻着手指头。穿着邮差服不方便下水也没事，就站在露天岩池边熏一熏热雾气，身上立马就暖和过来了，把寒气烘干净再飞呀。",
		"signature": "汤屋老板娘",
		"stamp_title": "云泉暖雾",
	},
	"observatory": {
		"place": "星穹遗迹岛",
		"prompt": "看观星台的信",
		"title": "浑天仪旁的信",
		"body": "我去取擦黄铜环的软布了，这最高处风大，你飞这么高上来，先站稳歇口气。\n\n大伙总以为我成天只顾着抬头看星轨，其实我最常往低处望，看看底下几座岛的热闹。你能驾着白云号一路爬升到这最高的地方来串门，比寻着新星星还让我高兴，多看看远处的云海再回程吧。",
		"signature": "老观星师",
		"stamp_title": "星穹铜仪",
	},
}

const UI := {
	"board_airship": "登上白云号",
	"call_airship": "召回白云号",
	"dock_at_fmt": "靠岸停泊 · %s",
	"takeoff_notice": "云海航道",
	"airship_help": "WASD 转向巡航   ·   空格 / Shift 升降   ·   E 靠岸停泊",
	"stamp_collected_fmt": "收到纪念邮票 · %s",
}

const TRANSITION_WHISPERS := [
	"晨风正掠过云海",
	"云层正顺着风慢慢散开",
	"远处的浮岛刚露出云端",
]
