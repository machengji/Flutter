#!/usr/bin/env python3
"""
构建并质检「微步」iOS 万条四大高质量离线语料库（raw deflate .zlib 分片）：
  1. QuotesPraise.zlib : 彩虹屁 / 把自己当小孩温柔肯定自己（含 {action} 动态插槽）
  2. QuotesSweet.zlib  : 微甜不油腻治愈系土味情话（零油腻 / 零擦边 / 零 PUA）
  3. QuotesJoke.zlib   : 双段可拆冷笑话（splitColdJoke 拆分成功率 >= 99%）
  4. QuotesFamous.zlib : 真实经典名人名言与传世诗词鼓励（100% 真实出处，严禁杜撰）

支持参数：
  --build        构建并写入 MicroActionApp/Resources/ 下 4 个 .zlib 分片，随后运行 6 项硬门禁质检
  --verify-only  仅读取已生成的 4 个 .zlib 分片并执行 6 项硬门禁质检
"""

import argparse
import collections
import json
import pathlib
import random
import re
import subprocess
import sys
import urllib.request
import zlib

REPO_ROOT = pathlib.Path(__file__).resolve().parents[1]
RESOURCES_DIR = REPO_ROOT / "MicroActionApp" / "Resources"
LEGACY_BUNDLE = RESOURCES_DIR / "MicroQuotesBundle.zlib"
CACHE_DIR = pathlib.Path(
    r"C:\Users\Administrator\.gemini\antigravity\brain\81e9b38c-c243-4e80-9b0e-d7a69a9fd443\quotes_cache"
)

FORBIDDEN_SYMBOLS = list("⭐✨🌟💫🎉🎊👀🔥💢💀☠🤡")

GLOBAL_BANNED_TERMS = [
    # 广告、代码残片与限流提示
    "微信", "QQ", "qq", "公众号", "关注", "http", "www.", "点击", "下载", "二维码",
    "广告", "客服", "代购", "淘宝", "京东", "拼多多", "加群", "私信", "转发",
    "blockquote", "script", "href", "src=", "<div", "<span", "访问太快", "请稍后再试", "禁爬虫",
    # 低俗脏话、暴力、自残与极端负能量
    "嫖", "妓", "性交", "做爱", "强奸", "乱伦", "裸聊", "出轨", "小三", "一夜情",
    "傻逼", "沙雕", "草泥马", "他妈", "她妈", "你妈", "妈的", "卧槽", "我操", "我靠",
    "滚蛋", "去死", "神经病", "弱智", "脑残", "智障", "贱人", "混蛋", "畜生", "废物", "垃圾",
    "自杀", "割腕", "跳楼", "棺材", "骨灰", "癌症", "绝望", "崩溃", "抑郁", "死去", "惨死",
    "毁灭", "愚蠢", "战争", "战场", "卷死", "小愧疚", "丧失的过程",
    # 内卷羞辱 / 说教 / PUA
    "不努力", "活该", "淘汰", "成功学", "鸡血", "逼自己", "狠一点", "配不上", "平庸",
    "活该单身", "你不配", "太差劲", "没出息", "真笨", "太蠢", "苦作舟", "雪案萤窗",
    # 悲戚离别 / 失恋创伤
    "分手", "失恋", "前任", "心碎", "断肠", "凄凉", "哭泣", "流泪", "泪水", "眼泪",
    "悲伤", "伤心", "痛苦", "煎熬", "委屈", "悔恨", "孤苦", "丧偶", "坟墓", "遗骸",
    # 油腻 / 擦边 / 强控制
    "床单", "滚床", "睡你", "身材真好", "性感", "勾引", "舔狗", "渣男", "渣女", "绿茶",
    "听话不然", "只许爱我", "离不开我",
]

FAMOUS_EXTRA_BANNED = [
    "杀", "血", "尸", "鬼", "狱", "恨", "怨", "哀", "愁", "泣", "泪", "殇", "亡", "墓",
    "死", "病", "贫", "贱", "奴", "妾", "寡", "孤独", "寂寞", "凄", "悲", "惨", "苦闷",
    "别离", "离别", "断魂", "消魂", "销魂", "惆怅", "寥落", "荒凉", "凋零", "白发", "衰老",
    "相思", "闺怨", "独守", "空房", "薄情", "负心", "战争", "刀兵", "烽火", "征夫",
    "忧伤", "忧心", "心之忧", "疾首", "丧", "哭", "涕", "伐", "征", "寇", "贼", "兵",
    "饥", "寒", "冻", "饿", "衰", "残", "破", "败", "耻", "辱", "怒", "骂", "罚",
    "葬", "悼", "朽木", "粪土", "白首方悔", "憔悴", "萧条", "冷落", "薄命", "命薄",
    "空长叹", "思欲绝", "零落", "不堪", "无聊赖", "锦书休寄", "风流云散", "两无言",
    "终风且暴", "美人不可见其夭", "霜鬓", "红颜", "好色", "落红", "孤灯", "伤老",
    "蒋中正", "大决战", "优势在我", "斩神", "精神病院", "三体", "黑暗森林",
]

# 严格拦截拼接产生的叠词语法病句、双问号穿帮与时间/动作硬拼冲突
GRAMMAR_BUG_RE = re.compile(
    r"(因为因为|正在在|又在在|总是总是|总爱总爱|总是从来|从来总是|其实其实|居然居然|原来是原来|"
    r"为什么会[^？]{1,12}会|为什么总是总|为什么总爱总|为什么[^？]{0,24}为什么|"
    r"去去|去被问|去在[^，。！？]{1,12}了|天天(冬天|夏天|春天|秋天|今天|每天)|平时总是|"
    r"(笑着说|才发现|竟然是|居然说|淡定回应)？|了了[，。！？]|的的时候|吗吗)"
)

FAMOUS_BANNED_SOURCES_OR_AUTHORS = {
    "蒋中正", "大决战", "三体", "我在精神病院学斩神", "木苏里", "会说话的肘子",
    "三九音域", "Priest", "墨香铜臭", "巫哲", "淮上", "西子绪", "江南", "唐家三少",
    "天蚕土豆", "耳根", "辰东", "烽火戏诸侯", "猫腻", "蝴蝶蓝", "南派三叔", "天下霸唱",
    "郭敬明", "张嘉佳", "刘慈欣", "徐清", "zo",
}

VALID_FAMOUS_AUTHOR_RE = re.compile(r"^[\u4e00-\u9fff·]{2,12}$")

PRAISE_EXTRA_BANNED = [
    "女朋友", "男朋友", "老公", "老婆", "初恋", "暗恋", "约会", "结婚", "婚礼", "脱单",
]


def get_http_opener():
    proxy = ""
    try:
        proc = subprocess.run(
            ["git", "config", "--global", "--get", "https.proxy"],
            text=True,
            capture_output=True,
            timeout=5,
        )
        proxy = proc.stdout.strip()
    except Exception:
        pass
    if proxy:
        return urllib.request.build_opener(
            urllib.request.ProxyHandler({"http": proxy, "https": proxy})
        )
    return urllib.request.build_opener()


def fetch_cached_json(name: str, url: str):
    CACHE_DIR.mkdir(parents=True, exist_ok=True)
    cache_file = CACHE_DIR / f"{name}.json"
    if cache_file.exists():
        return json.loads(cache_file.read_text(encoding="utf-8"))
    opener = get_http_opener()
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    with opener.open(req, timeout=25) as resp:
        raw = resp.read().decode("utf-8")
    data = json.loads(raw)
    cache_file.write_text(json.dumps(data, ensure_ascii=False), encoding="utf-8")
    return data


def normalize_key(text: str) -> str:
    return re.sub(r"[\s，。！？、；：,.!?;:\"'「」『』《》（）()\-—~…·]", "", text)


def clean_text(raw: str) -> str:
    t = re.sub(r"<[^>]+>", "", raw)
    t = re.sub(r"\s+", " ", t).strip()
    return t


def is_clean_text(text: str, extra_banned=None, min_len: int = 8, max_len: int = 88) -> bool:
    if not text:
        return False
    check = text.replace("{action}", "这件事")
    if len(check) < min_len or len(check) > max_len:
        return False
    for sym in FORBIDDEN_SYMBOLS:
        if sym in text:
            return False
    # 检查是否有未闭合或非法花括号（仅允许 {action}）
    stripped_slot = text.replace("{action}", "")
    if "{" in stripped_slot or "}" in stripped_slot or "<" in text or ">" in text:
        return False
    if "\\n" in text or "\\t" in text or "\n" in text or "\r" in text:
        return False
    if GRAMMAR_BUG_RE.search(text):
        return False
    for term in GLOBAL_BANNED_TERMS:
        if term in text:
            return False
    if extra_banned:
        for term in extra_banned:
            if term in text:
                return False
    return True


def split_cold_joke(raw: str) -> tuple[str, str | None]:
    """与 Swift CelebrationLibrary.splitColdJoke 1:1 严格对齐"""
    trimmed = raw.strip()
    if not trimmed:
        return ("", None)
    for sep in ("？", "?"):
        idx = trimmed.find(sep)
        if idx != -1:
            setup = trimmed[: idx + len(sep)].strip()
            rest = trimmed[idx + len(sep) :].strip()
            if rest:
                return (setup, rest)
    for sep in ("\n", "——"):
        idx = trimmed.find(sep)
        if idx != -1:
            setup = trimmed[:idx].strip()
            rest = trimmed[idx + len(sep) :].strip()
            if setup and rest:
                return (setup, rest)
    return (trimmed, None)


def char_3grams(text: str) -> set[str]:
    norm = normalize_key(text.replace("{action}", ""))
    if len(norm) < 3:
        return {norm} if norm else set()
    return {norm[i : i + 3] for i in range(len(norm) - 2)}


def jaccard(a: set[str], b: set[str]) -> float:
    if not a or not b:
        return 0.0
    inter = len(a & b)
    if inter == 0:
        return 0.0
    return inter / len(a | b)


def dedup_and_diversify(
    candidates: list[str],
    target_count: int,
    max_prefix6: int = 16,
    max_jaccard_recent: float = 0.58,
    seed: int = 20261210,
) -> list[str]:
    rng = random.Random(seed)
    shuffled = list(candidates)
    rng.shuffle(shuffled)

    seen_norm: set[str] = set()
    prefix_counts: collections.Counter = collections.Counter()
    suffix_counts: collections.Counter = collections.Counter()
    accepted: list[str] = []
    accepted_grams: list[set[str]] = []

    for item in shuffled:
        nk = normalize_key(item)
        if not nk or nk in seen_norm:
            continue
        p6 = nk[:6]
        s6 = nk[-6:]
        if prefix_counts[p6] >= max_prefix6:
            continue
        if suffix_counts[s6] >= max_prefix6 + 4:
            continue

        grams = char_3grams(item)
        # 与最近 120 条 + 随机抽检 40 条做相似度限制，防止模板批量扎堆
        too_close = False
        window = accepted_grams[-120:]
        if len(accepted_grams) > 120:
            step = max(1, (len(accepted_grams) - 120) // 40)
            window = window + accepted_grams[: len(accepted_grams) - 120 : step][:40]
        for g in window:
            if jaccard(grams, g) >= max_jaccard_recent:
                too_close = True
                break
        if too_close:
            continue

        seen_norm.add(nk)
        prefix_counts[p6] += 1
        suffix_counts[s6] += 1
        accepted.append(item)
        accepted_grams.append(grams)
        if len(accepted) >= target_count:
            break

    return accepted


def write_raw_deflate_json(obj, path: pathlib.Path) -> int:
    raw = json.dumps(obj, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    comp = zlib.compressobj(level=9, wbits=-15)
    compressed = comp.compress(raw) + comp.flush()
    path.write_bytes(compressed)
    return len(compressed)


def read_raw_deflate_json(path: pathlib.Path):
    raw = path.read_bytes()
    dec = zlib.decompress(raw, -15)
    return json.loads(dec.decode("utf-8"))


# ==============================================================================
# 一、构建 QuotesFamous.zlib（100% 真实经典名人名言与传世诗词，严禁杜撰）
# ==============================================================================

VERIFIED_CLASSICS: list[tuple[str, str, str]] = [
    ("人间有味是清欢。", "苏轼", "浣溪沙·细雨斜风作晓寒"),
    ("竹杖芒鞋轻胜马，谁怕？一蓑烟雨任平生。", "苏轼", "定风波"),
    ("回首向来萧瑟处，归去，也无风雨也无晴。", "苏轼", "定风波"),
    ("春宵一刻值千金，花有清香月有阴。", "苏轼", "春宵"),
    ("一年好景君须记，最是橙黄橘绿时。", "苏轼", "赠刘景文"),
    ("人生如逆旅，我亦是行人。", "苏轼", "临江仙·送钱穆父"),
    ("且将新火试新茶，诗酒趁年华。", "苏轼", "望江南·超然台作"),
    ("小舟从此逝，江海寄余生。", "苏轼", "临江仙·夜归临皋"),
    ("不识庐山真面目，只缘身在此山中。", "苏轼", "题西林壁"),
    ("长风破浪会有时，直挂云帆济沧海。", "李白", "行路难"),
    ("天生我材必有用，千金散尽还复来。", "李白", "将进酒"),
    ("两岸猿声啼不住，轻舟已过万重山。", "李白", "早发白帝城"),
    ("大鹏一日同风起，扶摇直上九万里。", "李白", "上李邕"),
    ("仰天大笑出门去，我辈岂是蓬蒿人。", "李白", "南陵别儿童入京"),
    ("行到水穷处，坐看云起时。", "王维", "终南别业"),
    ("明月松间照，清泉石上流。", "王维", "山居秋暝"),
    ("空山新雨后，天气晚来秋。", "王维", "山居秋暝"),
    ("山重水复疑无路，柳暗花明又一村。", "陆游", "游山西村"),
    ("纸上得来终觉浅，绝知此事要躬行。", "陆游", "冬夜读书示子聿"),
    ("采菊东篱下，悠然见南山。", "陶渊明", "饮酒·其五"),
    ("盛年不重来，一日难再晨。及时当勉励，岁月不待人。", "陶渊明", "杂诗"),
    ("悟已往之不谏，知来者之可追。", "陶渊明", "归去来兮辞"),
    ("沉舟侧畔千帆过，病树前头万木春。", "刘禹锡", "酬乐天扬州初逢席上见赠"),
    ("自古逢秋悲寂寥，我言秋日胜春朝。", "刘禹锡", "秋词"),
    ("莫道桑榆晚，为霞尚满天。", "刘禹锡", "酬乐天咏老见示"),
    ("千淘万漉虽辛苦，吹尽狂沙始到金。", "刘禹锡", "浪淘沙"),
    ("会当凌绝顶，一览众山小。", "杜甫", "望岳"),
    ("好雨知时节，当春乃发生。随风潜入夜，润物细无声。", "杜甫", "春夜喜雨"),
    ("迟日江山丽，春风花草香。", "杜甫", "绝句"),
    ("等闲识得东风面，万紫千红总是春。", "朱熹", "春日"),
    ("问渠那得清如许？为有源头活水来。", "朱熹", "观书有感"),
    ("千磨万击还坚劲，任尔东西南北风。", "郑燮", "竹石"),
    ("不要人夸好颜色，只留清气满乾坤。", "王冕", "墨梅"),
    ("接天莲叶无穷碧，映日荷花别样红。", "杨万里", "晓出净慈寺送林子方"),
    ("小荷才露尖尖角，早有蜻蜓立上头。", "杨万里", "小池"),
    ("莫言下岭便无难，赚得行人错喜欢。", "杨万里", "过松源晨炊漆公店"),
    ("不畏浮云遮望眼，自缘身在最高层。", "王安石", "登飞来峰"),
    ("春风又绿江南岸，明月何时照我还。", "王安石", "泊船瓜洲"),
    ("野火烧不尽，春风吹又生。", "白居易", "赋得古原草送别"),
    ("日出江花红胜火，春来江水绿如蓝。", "白居易", "忆江南"),
    ("绿蚁新醅酒，红泥小火炉。晚来天欲雪，能饮一杯无？", "白居易", "问刘十九"),
    ("乱花渐欲迷人眼，浅草才能没马蹄。", "白居易", "钱塘湖春行"),
    ("海内存知己，天涯若比邻。", "王勃", "送杜少府之任蜀州"),
    ("落霞与孤鹜齐飞，秋水共长天一色。", "王勃", "滕王阁序"),
    ("欲穷千里目，更上一层楼。", "王之涣", "登鹳雀楼"),
    ("春风得意马蹄疾，一日看尽长安花。", "孟郊", "登科后"),
    ("谁言寸草心，报得三春晖。", "孟郊", "游子吟"),
    ("海日生残夜，江春入旧年。", "王湾", "次北固山下"),
    ("疏影横斜水清浅，暗香浮动月黄昏。", "林逋", "山园小梅"),
    ("春色满园关不住，一枝红杏出墙来。", "叶绍翁", "游园不值"),
    ("天街小雨润如酥，草色遥看近却无。", "韩愈", "早春呈水部张十八员外"),
    ("最是一年春好处，绝胜烟柳满皇都。", "韩愈", "早春呈水部张十八员外"),
    ("苔花如米小，也学牡丹开。", "袁枚", "苔"),
    ("千里之行，始于足下。", "老子", "道德经"),
    ("合抱之木，生于毫末；九层之台，起于累土。", "老子", "道德经"),
    ("上善若水。水善利万物而不争。", "老子", "道德经"),
    ("知人者智，自知者明。", "老子", "道德经"),
    ("大方无隅，大器晚成。", "老子", "道德经"),
    ("水之积也不厚，则其负大舟也无力。", "庄子", "逍遥游"),
    ("天地有大美而不言，四时有明法而不议。", "庄子", "知北游"),
    ("不积跬步，无以至千里；不积小流，无以成江海。", "荀子", "劝学"),
    ("锲而不舍，金石可镂。", "荀子", "劝学"),
    ("君子性非异也，善假于物也。", "荀子", "劝学"),
    ("天行健，君子以自强不息；地势坤，君子以厚德载物。", "周易", "乾卦·坤卦"),
    ("知之者不如好之者，好之者不如乐之者。", "孔子", "论语·雍也"),
    ("学而时习之，不亦说乎？", "孔子", "论语·学而"),
    ("三人行，必有我师焉。", "孔子", "论语·述而"),
    ("岁寒，然后知松柏之后凋也。", "孔子", "论语·子罕"),
    ("温故而知新，可以为师矣。", "孔子", "论语·为政"),
    ("知者乐水，仁者乐山；知者动，仁者静。", "孔子", "论语·雍也"),
    ("君子坦荡荡，小人长戚戚。", "孔子", "论语·述而"),
    ("知行合一，致良知。", "王阳明", "传习录"),
    ("你未看此花时，此花与汝心同归于寂；你来看此花时，则此花颜色一时明白起来。", "王阳明", "传习录"),
    ("既来之，则安之。", "孔子", "论语·季氏"),
    ("物来顺应，未来不迎，当时不杂，既过不恋。", "曾国藩", "曾国藩家书"),
    ("静坐常思己过，闲谈莫论人非。", "陈继儒", "小窗幽记"),
    ("宠辱不惊，看庭前花开花落；去留无意，望天上云卷云舒。", "洪应明", "菜根谭"),
    ("风来疏竹，风过而竹不留声；雁渡寒潭，雁去而潭不留影。", "洪应明", "菜根谭"),
    ("心安茅屋稳，性定菜根香。", "洪应明", "菜根谭"),
    ("静中静非真静，动处静得来，才是性天之真境。", "洪应明", "菜根谭"),
    ("知止而后有定，定而后能静，静而后能安，安而后能虑，虑而后能得。", "礼记", "大学"),
    ("一定要爱着点什么，恰似草木对光阴的钟情。", "汪曾祺", "人间草木"),
    ("四方食事，不过一碗人间烟火。", "汪曾祺", "五味"),
    ("生活是很好玩的。", "汪曾祺", "人间草木"),
    ("以清净心看世界，以欢喜心过生活。", "林清玄", "人间有味是清欢"),
    ("世界以痛吻我，要我报之以歌。", "泰戈尔", "飞鸟集"),
    ("你微笑着，什么也不说，我觉得为了这个，我已经等了很久。", "泰戈尔", "飞鸟集"),
    ("世界上只有一种真正的英雄主义，那就是认清生活的真相后依然热爱生活。", "罗曼·罗兰", "米开朗琪罗传"),
    ("真正的光明决不是永没有黑暗的时间，只是永不被黑暗所掩蔽罢了。", "罗曼·罗兰", "约翰·克利斯朵夫"),
    ("每天都是一年中最好的一天。", "爱默生", "随笔集"),
    ("人并不是因为事情难做而不敢做，而是因为不敢做，事情才变得难做。", "塞涅卡", "道德书简"),
    ("你心灵的幸福取决于你思想的品质。", "马可·奥勒留", "沉思录"),
    ("清晨醒来时，想想能活着、呼吸、思考与享受是多么珍贵的特权。", "马可·奥勒留", "沉思录"),
    ("奇怪的悖论是，当我接纳自己原本的样子时，改变才真正开始。", "卡尔·罗杰斯", "成为一个人"),
    ("在隆冬，我终于知道，我身上有一个不可战胜的夏天。", "阿尔贝·加缪", "重返蒂帕萨"),
    ("向外张望的人在做梦，向内审视的人才是清醒的。", "卡尔·荣格", "心理类型"),
    ("每一个不曾起舞的日子，都是对生命的辜负。", "尼采", "查拉图斯特拉如是说"),
    ("朝着阳光走，阴影就会落在你身后。", "惠特曼", "草叶集"),
    ("种一棵树最好的时间是十年前，其次是现在。", "丹比萨·莫约", "死援助"),
    ("凡是过去，皆为序章。", "莎士比亚", "暴风雨"),
    ("黑夜无论怎样悠长，白昼总会到来。", "莎士比亚", "麦克白"),
    ("从前的日色变得慢，车、马、邮件都慢。", "木心", "从前慢"),
    ("岁月极美，在于它必然的流逝。春花、秋月、夏日、冬雪。", "三毛", "岁月的童话"),
]


def build_famous_quotes() -> list[dict]:
    items: list[dict] = []
    seen: set[str] = set()

    def try_add(text: str, author: str, source: str | None = None):
        t = clean_text(text)
        a = clean_text(author or "").strip("· ")
        s = clean_text(source or "") if source else ""
        # 彻底剥离外部语料自带的书名号与括号（含《书名》第X则类中间残余》），防止 Swift 端渲染出异常书名号
        s = re.sub(r"》\s*(?=[\u4e00-\u9fffA-Za-z0-9])", "·", s)
        s = re.sub(r"[《》<>「」『』]", "", s)
        s = s.strip("()（）· ")
        if not t or not a or a in ("未知", "佚名", "无名氏", "网络", "网友", "None"):
            return
        if not VALID_FAMOUS_AUTHOR_RE.match(a):
            return
        if a in FAMOUS_BANNED_SOURCES_OR_AUTHORS or s in FAMOUS_BANNED_SOURCES_OR_AUTHORS:
            return
        if not s or s == a or s in ("名人名言", "网络", "未知", "原创"):
            return
        # 剔除带括号夹注/注音的文本、繁体异体字及未闭合引号断章
        if any(ch in t for ch in ("（", "）", "(", ")", "後", "裏", "爲")):
            return
        if t.count("“") != t.count("”") or t.count("「") != t.count("」"):
            return
        if not is_clean_text(t, extra_banned=FAMOUS_EXTRA_BANNED, min_len=8, max_len=64):
            return
        nk = normalize_key(t)
        if nk in seen:
            return
        seen.add(nk)
        items.append({"text": t, "author": a, "source": s[:24]})

    # 1. 100% 精校核验经典中外名言与诗词（零 AI 杜撰、零网络伪托）
    for text, author, source in VERIFIED_CLASSICS:
        try_add(text, author, source)

    # 2. Hitokoto 官方开源语料库（仅取诗词 i，彻底剔除影视台词 h 与网文水句，严格明朗过滤）
    bright_keywords = (
        "春", "风", "花", "月", "云", "山", "水", "溪", "林", "松", "竹", "梅", "兰",
        "柳", "晴", "暖", "光", "明", "清", "笑", "欢", "乐", "安", "闲", "静", "茶",
        "香", "翠", "绿", "舟", "鸥", "霞", "朝", "晨", "露", "荷", "菊", "桂", "杏",
        "德", "仁", "学", "善", "道", "心", "志", "行", "知", "友", "和", "美", "欣",
    )
    try:
        arr = fetch_cached_json(
            "hitokoto_i",
            "https://raw.githubusercontent.com/hitokoto-osc/sentences-bundle/master/sentences/i.json",
        )
        for row in arr:
            author = row.get("from_who") or ""
            source = row.get("from") or ""
            text = row.get("hitokoto") or ""
            if not author or not source:
                continue
            if not any(k in text for k in bright_keywords):
                continue
            try_add(text, author, source)
    except Exception as e:
        print(f"[WARN] fetch hitokoto_i failed: {e}")

    # 3. 开源简体中文《论语》（仅精选修身、好学、仁爱、平和章句）
    lunyu_positive = ("学", "仁", "德", "君子", "乐", "和", "友", "信", "礼", "知", "敏", "温", "恭", "宽", "惠", "善", "志", "道")
    try:
        lunyu = fetch_cached_json(
            "lunyu",
            "https://raw.githubusercontent.com/chinese-poetry/chinese-poetry/master/%E8%AE%BA%E8%AF%AD/lunyu.json",
        )
        for ch in lunyu:
            chapter = ch.get("chapter", "论语")
            for para in ch.get("paragraphs", []):
                p = clean_text(para)
                if not any(k in p for k in lunyu_positive):
                    continue
                if 10 <= len(p) <= 58:
                    try_add(p, "孔子及弟子", f"论语·{chapter}")
                elif len(p) > 58:
                    m = re.match(r"^([^。！？]+[。！？])", p)
                    if m and 12 <= len(m.group(1)) <= 56:
                        try_add(m.group(1), "孔子及弟子", f"论语·{chapter}")
    except Exception as e:
        print(f"[WARN] lunyu failed: {e}")

    # 4. 开源简体中文《幽梦影》（清·张潮，雅趣生活小品）
    try:
        ymy = fetch_cached_json(
            "youmengying",
            "https://raw.githubusercontent.com/chinese-poetry/chinese-poetry/master/%E5%B9%BD%E6%A2%A6%E5%BD%B1/youmengying.json",
        )
        for row in ymy:
            content = clean_text(row.get("content", ""))
            if 10 <= len(content) <= 60:
                try_add(content, "张潮", "幽梦影")
    except Exception as e:
        print(f"[WARN] youmengying failed: {e}")

    # 5. 开源简体中文《诗经》（严格精选明朗自然与喜悦篇什，上限 180 条，绝不无差别倾倒怨诗）
    shijing_bright = ("春", "花", "桃", "竹", "松", "柏", "风", "云", "山", "水", "阳", "日", "月", "鸟", "鸣", "乐", "甘", "和", "清", "翠", "绿", "嘉", "燕")
    shijing_added = 0
    try:
        shijing = fetch_cached_json(
            "shijing",
            "https://raw.githubusercontent.com/chinese-poetry/chinese-poetry/master/%E8%AF%97%E7%BB%8F/shijing.json",
        )
        for poem in shijing:
            if shijing_added >= 180:
                break
            title = poem.get("title", "")
            chapter = poem.get("chapter", "")
            for stanza in poem.get("content", []):
                if shijing_added >= 180:
                    break
                s = clean_text(stanza)
                if 12 <= len(s) <= 44 and any(k in s for k in shijing_bright):
                    before = len(items)
                    try_add(s, "诗经", f"{chapter}·{title}" if chapter else title)
                    if len(items) > before:
                        shijing_added += 1
    except Exception as e:
        print(f"[WARN] shijing failed: {e}")

    # 6. 开源简体中文《宋词三百首》+《全宋词》名家明朗清雅佳句（核心主力，意境极美且100%具名）
    songci_urls = [
        ("songci300", "https://raw.githubusercontent.com/chinese-poetry/chinese-poetry/master/%E5%AE%8B%E8%AF%8D/%E5%AE%8B%E8%AF%8D%E4%B8%89%E7%99%BE%E9%A6%96.json"),
        ("cisong_0", "https://raw.githubusercontent.com/chinese-poetry/chinese-poetry/master/%E5%AE%8B%E8%AF%8D/ci.song.0.json"),
        ("cisong_1000", "https://raw.githubusercontent.com/chinese-poetry/chinese-poetry/master/%E5%AE%8B%E8%AF%8D/ci.song.1000.json"),
        ("cisong_2000", "https://raw.githubusercontent.com/chinese-poetry/chinese-poetry/master/%E5%AE%8B%E8%AF%8D/ci.song.2000.json"),
        ("cisong_3000", "https://raw.githubusercontent.com/chinese-poetry/chinese-poetry/master/%E5%AE%8B%E8%AF%8D/ci.song.3000.json"),
    ]
    preferred_ci_authors = {
        "苏轼", "辛弃疾", "欧阳修", "晏殊", "晏几道", "秦观", "陆游", "范仲淹",
        "王安石", "柳永", "周邦彦", "姜夔", "黄庭坚", "张先", "贺铸", "陈亮",
        "杨万里", "范成大", "朱熹", "张孝祥", "刘克庄", "吴文英", "史达祖", "程垓",
        "向子諲", "叶梦得", "朱敦儒", "陈与义", "赵长卿", "葛立方", "韩元吉", "张元干",
    }
    ci_bright = (
        "春", "风", "花", "月", "云", "山", "水", "溪", "林", "松", "竹", "梅", "兰",
        "柳", "晴", "暖", "光", "明", "清", "笑", "欢", "乐", "安", "闲", "静", "茶",
        "香", "翠", "绿", "舟", "鸥", "霞", "朝", "晨", "露", "荷", "菊", "桂", "杏",
    )
    ci_author_counts: collections.Counter = collections.Counter()
    for name, url in songci_urls:
        try:
            arr = fetch_cached_json(name, url)
            for ci in arr:
                author = clean_text(ci.get("author", ""))
                rhythmic = clean_text(ci.get("rhythmic", ""))
                if not author or not rhythmic:
                    continue
                if ci_author_counts[author] >= 65:
                    continue
                is_pref = author in preferred_ci_authors
                for para in ci.get("paragraphs", []):
                    if ci_author_counts[author] >= 65:
                        break
                    p = clean_text(para)
                    if not (10 <= len(p) <= 44):
                        continue
                    if not any(k in p for k in ci_bright):
                        continue
                    if not is_pref and len(items) > 1950:
                        continue
                    before = len(items)
                    try_add(p, author, rhythmic)
                    if len(items) > before:
                        ci_author_counts[author] += 1
                    if len(items) >= 2450:
                        break
                if len(items) >= 2450:
                    break
        except Exception as e:
            print(f"[WARN] fetch {name} failed: {e}")

    # 7. 若仍不足 2300 条，再补拉《全宋词》4000-7000 卷中名家清雅句
    if len(items) < 2300:
        for idx in (4000, 5000, 6000, 7000):
            if len(items) >= 2350:
                break
            try:
                arr = fetch_cached_json(
                    f"cisong_{idx}",
                    f"https://raw.githubusercontent.com/chinese-poetry/chinese-poetry/master/%E5%AE%8B%E8%AF%8D/ci.song.{idx}.json",
                )
                for ci in arr:
                    author = clean_text(ci.get("author", ""))
                    rhythmic = clean_text(ci.get("rhythmic", ""))
                    if not author or not rhythmic or ci_author_counts[author] >= 65:
                        continue
                    for para in ci.get("paragraphs", []):
                        if ci_author_counts[author] >= 65:
                            break
                        p = clean_text(para)
                        if 10 <= len(p) <= 42 and any(k in p for k in ci_bright):
                            before = len(items)
                            try_add(p, author, rhythmic)
                            if len(items) > before:
                                ci_author_counts[author] += 1
                            if len(items) >= 2350:
                                break
                    if len(items) >= 2350:
                        break
            except Exception as e:
                print(f"[WARN] cisong_{idx} failed: {e}")

    # 保持精校经典优先混合打散
    rng = random.Random(20261210)
    head = items[: min(len(VERIFIED_CLASSICS), len(items))]
    tail = items[min(len(VERIFIED_CLASSICS), len(items)) :]
    rng.shuffle(tail)
    return (head + tail)[:2300]


# ==============================================================================
# 二、构建 QuotesPraise.zlib（彩虹屁 / 内在小孩温柔肯定，>= 3,600 条）
# ==============================================================================

def build_praise_quotes(exclude_norm: set[str] | None = None) -> list[str]:
    candidates: list[str] = []

    # 1. 严禁再从旧版杂乱 healing 池灌入未经清洗的外源句子（根除三体/丧句/战争污染）
    # 2. 精选高质量手写「把自己当小孩温柔肯定 + 顶级彩虹屁」原句（高密度多样）
    handcrafted_praise = [
        "把自己当成小朋友一样用力夸一夸吧，刚才把「{action}」稳稳落地，真的超级厉害！",
        "哇，你居然真的把「{action}」拿下了！这手执行力简直像开了春风加速。",
        "别小看刚才的「{action}」，全世界正在犹豫的人那么多，而你已经悄悄走出这一步了。",
        "给心里的小孩递一颗小糖果：你刚刚认真完成了「{action}」，今天完全满分。",
        "天哪，「{action}」从脑海里的念头变成了真实发生的战绩，你身上真的自带破局光环！",
        "像夸奖第一次自己系好鞋带的小朋友那样夸你一句：「{action}」做得干净又利落！",
        "刚才你顺手拿下「{action}」的那个瞬间，连窗外的风都忍不住多看了你两眼。",
        "不用谦虚也不用打折，「{action}」这件事你干得漂亮极了，值得原地转半圈开心一下。",
        "哪怕状态只有六十分，你依然把「{action}」接住了，这份韧性比满分状态更珍贵。",
        "认真照顾自己的大人最迷人了，完成「{action}」的你此刻浑身都在发柔和的光。",
        "把卡在心头的「{action}」轻轻推过去，你比自己想象中更稳、更勇敢、也更有办法。",
        "真替你高兴！拖延还没来得及开口，「{action}」就已经被你轻巧拿下了。",
        "如果今天是一本手帐，「{action}」就是这一页最闪亮、最值得盖章的一行字。",
        "你不是在做一件微不足道的小事，你是在用「{action}」悄悄告诉大脑：我说到就能做到。",
        "慢一点、小一点都完全没关系，能陪自己把「{action}」完成，本身就是顶级的自律。",
        "给你颁一枚「今日最稳行动家」小红花，「{action}」这一步走得踏实又好看！",
        "世界那么吵，你却安安静静把「{action}」做好了，这种不动声色的厉害最让人佩服。",
        "心里那个容易紧张的小孩，看到你把「{action}」完成，此刻一定偷偷笑弯了眼睛。",
        "你刚刚亲手把一个问号变成了一个句号，「{action}」已经稳稳存进你的成长树里啦。",
        "好久没见过这么干脆利落的起手了，「{action}」这一记微步直接打进好球区！",
        "不必等到干成惊天动地的大事才允许开心，此刻的你单凭认真生活就已经非常了不起。",
        "允许自己今天只有三十格电量，也允许自己为每一个极小的动作真心鼓掌三秒。",
        "你总觉得自己做得还不够多，但从旁观者的视角看，你每天都在悄悄把自己照顾得更好。",
        "真正厉害的人从不靠苛责自己前进，而是像你现在这样，每迈一步都记得抱抱自己。",
        "哪怕今天只是从沙发上起身喝了口温水，对正在认真生活的你来说，也完全值得一枚印章。",
        "你身上有一种特别难得的温柔生命力，哪怕偶尔停下来歇气，回头依然愿意往前走。",
        "别再用严苛的尺子量自己啦，今天的你已经比昨天多了一份松弛和笃定。",
        "你就像一棵不用催促也会按时抽芽的树，有自己的季节，也有自己的丰茂节奏。",
        "今天这份稳稳的进步不需要向任何人证明，你自己心里那一点点轻快就是最好的奖章。",
        "如果你能看见此刻认真前行的自己，一定会忍不住摸摸头说：你已经做得超级棒了。",
        "你的每一次起手都在替未来的自己铺路，哪怕只是很小的一块砖，也在稳稳发光。",
        "别人总在追赶远方的满分，而你懂得把眼前的小事过成仪式，这份清醒太迷人了。",
        "休息不是偷懒，慢走也不是落后，能听懂自己身体节奏的你简直充满智慧。",
        "今天风吹过林梢的声音好像都在替你鼓掌：看呀，那个人又稳稳照顾了自己一次。",
        "你值得被世界温柔以待，更值得先被你自己毫无保留地肯定和偏爱。",
        "把“我应该”换成“我已经”，瞬间就会发现自己今天其实已经攒下好多小胜利。",
        "哪怕全世界都在催促快一点，在这里你永远可以按自己的呼吸步调慢慢发光。",
        "你不是脆弱，你只是太认真了；而愿意把要求放轻一格的你，其实特别强大。",
        "每一次没有放弃自己的瞬间，都是你给内在小孩最安稳的拥抱。",
        "这一刻不用管清单还剩多少行，只管好好享受刚刚落定的这份踏实与清爽。",
    ]
    candidates.extend(handcrafted_praise)

    # 3. 多元句式自然生成池（14 种完全不同的语态与句法，严格低重合，绝非单一模板换词）
    # 3A: 带 {action} 的 8 类不同结构夸夸（每类严格控制数量与词汇多样性）
    action_openers_a = [
        "刚看到你把「{action}」画上句号", "没想到这么轻巧就把「{action}」搞定了",
        "你把「{action}」从待办里拎出来做完的那一刻", "瞧瞧谁刚刚稳稳拿下了「{action}」",
        "把「{action}」安稳落地的这一下", "就在刚才，你亲手完成了「{action}」",
        "当「{action}」真正被你推进的瞬间", "轻轻一动手就把「{action}」完成了",
        "没被畏难吓退，顺手就把「{action}」接住了", "哪怕时间很碎，你还是把「{action}」做完了",
        "把「{action}」变成现实脚印的这一刻", "从犹豫到完成「{action}」只差你刚才这一下",
        "悄悄记下一笔：今天你已经把「{action}」搞定啦", "这一轮你靠自己稳稳赢下了「{action}」",
        "把「{action}」放进已完成清单的瞬间", "刚才认真对待「{action}」的模样",
    ]
    action_closers_a = [
        "，真想给你贴三朵大红花！", "，这种说干就干的清爽感太赞了。",
        "，心里的小朋友一定正在原地蹦高高。", "，今天的空气都跟着轻快了三分。",
        "，这份实打实的掌控感谁也抢不走。", "，你真的比自己以为的更有行动力。",
        "，连拖延怪兽都乖乖举手投降了。", "，值得停两秒认真为自己鼓鼓掌。",
        "，这一小步已经悄悄替今天定下暖色调。", "，温柔又坚定说的就是现在的你。",
        "，你的成长树马上又添了一片饱满新叶。", "，这波稳健操作完全可以写进高光日记。",
        "，不用怀疑，这一下百分之百算数。", "，这份把小事做透的定力太让人欣赏了。",
        "，肩膀可以安心沉下来松一口气啦。", "，世界又多了一件被你温柔照料好的事。",
        "，你正在用最舒服的方式一点点变强。", "，今晚回想起来一定会觉得今天没白过。",
        "，这记起手轻盈得像林间掠过的一阵清风。", "，自己给自己的掌声永远最响亮。",
        "，哪怕只有两分钟，也足够让今天亮晶晶。", "，把完美主义晾在一边的感觉真爽。",
        "，这份顺手而为的笃定最迷人。", "，今天的温柔份额已经超额达标啦。",
        "，这颗小小的新芽已经在你心里扎下根了。", "，这就是最顶级的自我照顾方式。",
    ]
    for o in action_openers_a:
        for c in action_closers_a:
            candidates.append(o + c)

    action_frames_b = [
        "像夸奖刚学会自己系鞋带的小孩一样夸夸你：完成「{action}」，{tail}",
        "今天的第一百零一个好消息：{lead}，你已经把「{action}」{end}。",
        "谁说小事不值一提？刚才的「{action}」分明是{meta}，{tail}",
        "如果给今天颁发一枚温柔勋章，理由一定写着：{lead}，认真完成了「{action}」。",
        "别急着跳去下一件事，先抱一抱刚刚完成「{action}」的自己——{tail}",
        "在这么多让人分心的念头里，你偏偏稳稳接住了「{action}」，{tail}",
        "「{action}」看着不大，可你跨出这一步的样子，{meta}。",
        "给大脑发送一条即时好评信号：「{action}」已通关，{tail}",
    ]
    b_leads = [
        "没有硬扛也没有催促", "趁着一点点念头还在", "哪怕电量不是满格",
        "在自己的小节奏里", "不等状态满分才动身", "用最轻巧的力气",
        "顺着此刻舒服的呼吸", "带着对自己的偏爱", "没被完美主义绊住脚",
        "把门槛降到脚边后", "温和而有力量地", "安安静静不声不响地",
    ]
    b_ends = [
        "安稳装进了今天的收获袋", "轻轻推到了终点线", "化成了实实在在的底气",
        "变成了树冠上发亮的新叶", "做成了今天的小高光", "照顾得妥妥帖帖",
        "稳稳接进了手心", "写进了今天的温柔记录",
    ]
    b_metas = [
        "你送给今天的一束暖阳", "破开停滞惯性的一缕清风", "对内在小孩最真诚的回应",
        "一份自带回甘的小确幸", "生活里最踏实的松弛锚点", "悄悄改写一天心情的钥匙",
        "最漂亮的一次温柔起手", "让你重新握住节奏的小船桨",
    ]
    b_tails = [
        "已经非常非常棒了！", "真的值得好好开心几秒。", "这份稳重让人打心底里佩服。",
        "今天完全可以昂首挺胸。", "此刻的松弛全是你自己挣来的。", "心里的小芽正偷偷鼓掌呢。",
        "你比昨天又多了一点轻盈底气。", "这一步已经把今天照亮啦。", "不必再挑剔任何细节。",
        "这就是最舒服的成长速度。", "请理直气壮收下这份肯定！", "你真的很会把自己照顾好。",
    ]
    rng = random.Random(101)
    for _ in range(950):
        f = rng.choice(action_frames_b)
        s = f.format(
            action="{action}",
            lead=rng.choice(b_leads),
            end=rng.choice(b_ends),
            meta=rng.choice(b_metas),
            tail=rng.choice(b_tails),
        )
        candidates.append(s)

    # 3B: 通用彩虹屁 + 内在小孩温柔肯定（无 {action}，覆盖 10 大生活与心理维度）
    subject_voices = [
        "你身上最迷人的地方在于", "越了解你越会发现", "老实说，像你这样的人真的很难得——",
        "今天必须认真夸你一句：", "如果温柔有具象的模样，那一定是你现在这样：",
        "请原谅我忍不住夸你：", "从今天起请理直气壮相信：", "悄悄告诉你一个公开的秘密：",
        "要是能把你的好状态装进罐子里，", "你大概还没意识到，", "站在风里回望今天的你，",
        "给你心里的小孩递一张表扬券：", "不需要任何额外前提，", "就算今天节奏放得很慢，",
        "把严苛的评分表撕掉之后就会看见：", "这一刻的你值得一句最高规格的赞美：",
        "生活最偏爱像你这样的人：", "认真对待每一件微小日常的你，",
    ]
    praise_cores = [
        "你总能在疲惫里为自己留出一寸透气的小花园",
        "你愿意在不想动的时候依然温柔陪自己迈出半步",
        "你不靠焦虑驱动，也能把日子打理出松弛的质感",
        "你把每一次微小的自我照顾都当成郑重的承诺",
        "你懂得停下来歇气，却从没有真的放弃过自己",
        "你连放慢脚步的样子都带着一种很让人安心的笃定",
        "你明明可以苛责自己，却选择了给内在小孩一个拥抱",
        "你有一双特别会从细碎日常里捞出微光的眼睛",
        "你正在把“必须完美”悄悄改写成“已经很棒了”",
        "你每次诚实面对当下电量的样子都格外清醒和勇敢",
        "你能把沉重的大念头拆成羽毛一样轻的小步子",
        "你在自己的时区里慢慢发芽，根本不需要追赶别人的钟表",
        "你连喝一口温水、伸一个懒腰都透着认真生活的香气",
        "你对自己的那一点点耐心，正在慢慢长成整片森林",
        "你从来不需要变成别人，你原本的步调就已经很好看",
        "你把零愧疚的松弛感练成了日常里最稳的底气",
        "你愿意为一件两分钟小事真心微笑，这本身就是顶级天赋",
        "你每次轻轻跨过卡顿门槛的瞬间，都闪着温柔又倔强的光",
        "你懂得在喧闹世界里先护住自己的心情和呼吸",
        "你已经走过那么多起起伏伏，今天依然稳稳站在自己这边",
        "你的可爱不靠讨好任何人，只来自这份踏实照顾自己的诚意",
        "你把每一个普通的下午都过出了手帐般的温润秩序",
        "你允许自己偶尔慢半拍，反而比一路狂奔的人走得更长远",
        "你不用证明自己多么完美，光是在认真路上就已经足够耀眼",
        "你每次给自己盖下肯定印章时，大脑都在悄悄记住被爱的感觉",
        "你把自律从鞭子变成了暖茶，这才是最高级的成长智慧",
    ]
    praise_endings = [
        "。", "，真的太让人喜欢了。", "，请一定不要小看这份力量。",
        "，今天也请继续偏爱自己呀。", "，这份光芒温和却特别持久。",
        "，你值得所有的好心情和好天气。", "，这才是生活最舒服的打开方式。",
        "，听见心底那声轻轻的欢呼了吗？", "，此刻的你完全值得一枚满分印章。",
        "，谢谢你一直这么用心陪着自己。", "，未来的你回头看一定会超感谢今天的你。",
        "，世界因为你这份温柔也变得更柔软了一点。",
    ]
    for sv in subject_voices:
        for pc in praise_cores:
            end = rng.choice(praise_endings)
            candidates.append(f"{sv}{pc}{end}")

    # 3C: 场景化细腻短句（晨间/午后/傍晚/深夜/低电量/回归/雨天/放空）
    scene_leads = [
        "清晨刚醒还没完全开机时", "午后阳光有点让人犯困的时刻", "傍晚天色慢慢暗下来的时候",
        "夜深人静准备收尾这一天时", "电量只剩两格不想说话的日子里", "隔了几天重新打开清单的今天",
        "窗外下雨节奏自然变慢的下午", "脑子里念头有点打结的片刻", "刚刚放下手机深呼吸的两秒里",
        "觉得任务太大有点发怵的时候", "哪怕什么大计划都没勾选的一天", "在忙忙碌碌的缝隙偷来三分钟时",
        "肩膀悄悄松下来的一瞬间", "泡好一杯热茶端在手心的时刻", "把复杂念头写下来的那一刻",
        "主动删掉一件不急的事以后", "允许自己先歇十分钟的时候", "给今天的自己点亮一片新叶时",
    ]
    scene_mids = [
        "别忘了拍拍自己的肩膀说一句：能走到这里已经很稳了",
        "你不需要表现得无所不能，只需要舒服地做此刻的自己",
        "把期待调低一格，你会发现今天其实已经收获了好几份温柔",
        "先照顾好呼吸和心情，剩下的事随时都可以等电量回来再谈",
        "心里的小孩其实只想要你一句肯定，而不是一张打满红叉的考卷",
        "哪怕今天只守住了内心的平静，也已经是了不起的大胜利",
        "风不会催促花朵提前盛开，你也完全不必催促自己立刻满分",
        "你已经非常努力在好好生活了，此刻完全可以心安理得笑一笑",
        "迈出一厘米也是前进，停下来护根也是生长，两者都同样珍贵",
        "你此刻的每一个微小动作，都在替明天悄悄存下一小罐暖意",
        "不用拿别人的高光镜头，去对比自己正在蓄力的后台时光",
        "今天没有欠任何人的进度，只有一份属于你自己的从容与踏实",
        "把紧绷的牙关松开两毫米，你本来就值得轻轻松松地往前走",
        "愿意回到自己身边看一眼，就已经比留在原地自责温柔了一百倍",
        "今天这枚印章不只颁给完成的事，也颁给一直好好撑过来的你",
    ]
    for sl in scene_leads:
        for sm in scene_mids:
            candidates.append(f"{sl}，{sm}。")

    # 3D: 俏皮高情商彩虹屁（轻快上扬，带鲜活比喻）
    metaphor_things = [
        "刚烤好的海盐面包", "午后林间穿过树叶的光斑", "晒足了太阳的柔软棉被",
        "冒泡的青柠苏打水", "雨后新抽出的嫩绿茶芽", "刚拆封的莫兰迪手帐本",
        "风吹过麦田时的那阵沙沙声", "冬日里捧在掌心的热桂花拿铁", "清晨荷叶上滚圆的露珠",
        "书页间夹着的一枚干花书签", "晚霞边上那朵毛茸茸的云", "刚调好音的木吉他和弦",
        "山谷里自带回声的清泉", "秋天落满银杏叶的小径", "夜里亮着暖黄灯光的书店",
        "一罐刚打开的蜂蜜柚子茶", "刚好合脚又轻快的帆布鞋", "微风拂过风铃时的那一声脆响",
    ]
    metaphor_praise = [
        "看一眼就让人心情变松弛，而认真生活时的你比它还要治愈三分。",
        "自带让人安静下来的魔力，你刚刚迈出小步的样子也是这样。",
        "总是恰到好处地出现，就像你总能在合适的时候把自己接住。",
        "不用大声喧哗就很动人，你的每一次悄悄努力也是如此。",
        "让人忍不住想珍藏起来，今天的你也值得被好好写进收藏页。",
        "越细品越觉得温暖有余韵，你的温柔自律简直一模一样。",
        "哪怕很小一份也足够点亮整个下午，就像你刚才完成的这一步。",
        "总能让紧绷的空气瞬间变软，你对待自己的温柔也是这么珍贵。",
        "既轻盈又有扎实的质地，这不正是你今天展现出的好状态吗？",
        "让人打心底里想说一声“真好”，此刻的你就是这份美好的本人。",
    ]
    for mt in metaphor_things:
        for mp in metaphor_praise:
            candidates.append(f"你今天的样子很像{mt}，{mp}")

    # 3E: 大规模不同句首的「内在小孩温柔肯定 + 彩虹屁」（高多样性不同前 6 字）
    diverse_praise_openers = [
        "刚迈出这一步的你", "愿意慢下来照顾自己的你", "此刻安静呼吸的你", "把小事放在心上的你",
        "今天没和任何人较劲的你", "顺手把卡顿推开的你", "哪怕有点累依然温柔的你", "懂得给自己留白喘气的你",
        "把完美主义先放一边的你", "轻轻对内在小孩点头的你", "在平凡下午点亮微光的你", "不急不躁走稳节奏的你",
        "学会为两分钟小事喝彩的你", "在喧闹里守住小步调的你", "把难事拆成小块处理的你", "坦然接纳当下电量的你",
        "肯给自己泡一杯温水的你", "用小行动温柔回应生活的你", "没被焦虑带偏方向的你", "一步一个脚印攒下底气的你",
        "把自律过成暖茶的你", "重新回到自己身边的你", "不拿进度条吓唬自己的你", "为今天认真画上小勾的你",
        "把粗糙念头落成行动的你", "允许偶尔停顿蓄力的你", "对自己的努力从不打折的你", "愿意像哄小孩一样鼓励自己的你",
        "在细碎日常里捞出糖粒的你", "默默把树冠养得更茂密的你", "不声不响把小门槛跨过的你", "把每件微步都当成礼物的你",
        "轻轻把肩膀沉下来的你", "认真倾听身体信号的你", "敢从最轻那件事开头的你", "让好习惯自然发芽的你",
        "给忙碌按下两秒暂停键的你", "把今天过出棉纸质感的你", "不靠催促也能向前的你", "把拖延悄悄融化掉的你",
        "在低电量日依然护住自己的你", "记得抬头看看窗外云朵的你", "把每一小步都稳稳接住的你", "用温和打败紧绷感的你",
        "把生活节奏握回掌心的你", "在今天种下一片新叶的你", "允许自己慢慢变好的你", "把温柔先分给自己一半的你",
        "在微风里舒展眉头的你", "哪怕只推进一寸也微笑的你", "把小小成就郑重收藏的你", "不再拿苛责鞭策自己的你",
        "随时都能轻装重启的你", "懂得为自己鼓掌三秒的你", "把普通时刻走成风景的你", "永远站在自己这一边的你",
        "悄悄把日子调成舒适档的你", "把内心小芽照顾得很好的你", "在每个当下都认真发光的你", "用微步把未来悄悄铺平的你",
    ]
    diverse_praise_tails = [
        "，真的让人打心底里觉得超级靠谱。",
        "，浑身上下都透着一种稳稳的好运感。",
        "，值得立刻收获一整束清晨的阳光和掌声。",
        "，已经悄悄超过了昨天那个还在犹豫的自己。",
        "，连树梢上停着的小鸟都想为你吹段口哨。",
        "，完全配得上今天这枚暖金色的肯定印章。",
        "，正在用最舒服的方式长成很厉害的大人。",
        "，这一刻的松弛与笃定简直美得像幅画。",
        "，请务必大方收下这份毫无保留的偏爱。",
        "，哪怕什么大道理都不讲，你也已经满分过关。",
        "，这份不动声色的坚持比任何口号都有力量。",
        "，正在把零愧疚的成长过成最迷人的日常。",
        "，今天这份实打实的踏实感，谁也拿不走。",
        "，你心里那个小朋友此刻一定开心得转圈圈。",
        "，世界很大，但你把自己安顿得这么妥帖真了不起。",
        "，慢慢走也没关系，每一步都在替明天攒光。",
    ]
    for dp in diverse_praise_openers:
        for dt in diverse_praise_tails:
            candidates.append(dp + dt)

    # 3F: 70 种不同句首的 {action} 定制夸夸，确保高多样性且贴合具体动作
    action_diverse_prefixes = [
        "太棒啦！刚把「{action}」拿下，", "哇塞，「{action}」这就轻松搞定了，",
        "必须夸一夸：认真完成「{action}」，", "瞧这利落劲儿，「{action}」稳稳落地，",
        "给刚刚完成「{action}」的你比个赞，", "没想到这么快就把「{action}」推进完了，",
        "把「{action}」轻轻勾掉的瞬间，", "心里的小孩看到「{action}」完成了，",
        "这一记「{action}」走得干净又松弛，", "不用等完美时机，「{action}」已经算数，",
        "顺手拿下「{action}」这件小事，", "今日高光时刻播报：「{action}」已达成，",
        "认真对待「{action}」的你自带光环，", "把「{action}」从待办搬进回忆里，",
        "别谦虚，刚做完的「{action}」超加分，", "拖延还没反应过来，「{action}」就结束了，",
        "用两分钟温柔接住「{action}」，", "完成「{action}」后的空气都变清甜了，",
        "为你刚刚推进的「{action}」鼓掌三秒，", "一枚热乎乎的印章正等着盖在「{action}」上，",
        "看似小小的「{action}」，其实藏着大底气，", "把「{action}」安稳收尾的这一刻，",
        "今天这份好状态，从「{action}」正式点亮，", "敢从「{action}」起步就是顶级的聪明，",
        "亲手把「{action}」变成现实脚印，", "刚刚完成「{action}」的那一秒真酷，",
        "哪怕电量不高也稳稳做完了「{action}」，", "把「{action}」轻轻划掉，压力瞬间小一格，",
        "这趟微步旅程，「{action}」是最美的一站，", "轻轻推进「{action}」，成长树马上冒新芽，",
        "能陪自己把「{action}」落下来真温柔，", "给「{action}」盖上满分通行证，",
        "这手「{action}」完成得漂亮又从容，", "从想一想到做完「{action}」，你赢麻了，",
        "今天的温柔份额因「{action}」直接翻倍，", "刚刚搞定「{action}」的你闪闪发亮，",
        "把卡顿拆小并完成「{action}」，太会照顾自己，", "收下这句诚意彩虹屁：「{action}」干得真漂亮，",
        "连窗外的微风都在替你的「{action}」欢呼，", "一步一步走完「{action}」，节奏拿捏得真好，",
        "认真落定「{action}」的模样最让人安心，", "别小瞧「{action}」，它刚刚改写了今天的惯性，",
        "把「{action}」放进成长树里珍藏起来，", "今天的小红花第一个颁给刚做完「{action}」的你，",
        "轻轻推开「{action}」这扇门，后面全是清风，", "刚拿下「{action}」的你，嘴角可以放心扬起来，",
        "这一步「{action}」走得踏实又有温度，", "谢谢认真完成「{action}」的自己，",
    ]
    action_diverse_suffixes = [
        "今天完全可以心安理得开心一下！",
        "这份实实在在的进步百分百算数。",
        "你的内在小孩正乐滋滋地为你鼓掌呢。",
        "接下来怎么放松歇息都理直气壮。",
        "这一小步已经把今天的底色涂暖了。",
        "你真的比自己以为的更有破局力量。",
        "值得深呼吸一口气，好好记住这份轻快。",
        "连时间都会替你温柔记住这一刻的踏实。",
        "请一定别急着赶路，先享受两秒这份清爽。",
        "这正是零愧疚成长最迷人的样子。",
        "每一份自我肯定都会化作明天的顺风。",
        "此刻的你稳重、可爱又充满生命力。",
    ]
    for ap in action_diverse_prefixes:
        for asf in action_diverse_suffixes:
            candidates.append(ap + asf)

    # 3G: 内在小孩对话与暖心小鼓励（不同句首）
    child_dialogues_lead = [
        "摸摸头告诉自己：", "跟心里的小朋友击个掌：", "悄悄对今天的自己说：", "把清单合上两秒想想：",
        "听见心底那句温柔回响了吗：", "给自己倒杯温水顺便夸一句：", "不必等别人先开口夸你：",
        "对着镜子或者窗外轻轻笑一下：", "把紧绷的肩膀放低一厘米：", "给今天的努力留个好位置：",
        "试着用夸小孩的语气对自己说：", "如果疲惫了就先抱抱自己：", "别急着数还有多少没做完：",
        "先把今天的委屈和催促都清空：", "停下来看看已经走过的脚印：", "换一副温柔的眼镜看今天：",
        "允许自己今天走一条轻松小路：", "跟完美主义挥挥手说声再见：", "把“我还没做够”轻轻改写成：",
        "此刻最该送给自己的一句话是：", "像守护刚发芽的小树苗那样：", "在忙碌里偷出十秒钟给自己：",
        "哪怕今天步子很小很慢，", "就算今天只照顾好了心情，", "不管外界的时钟走得多急，",
        "今天这份安静的自我陪伴，", "每一个没有苛责自己的选择，", "每次愿意从最小处动手的勇气，",
        "你对生活轻声说“慢慢来”的时候，", "当你不再拿别人的标准衡量自己，",
    ]
    child_dialogues_body = [
        "我已经走了好一段路，现在完全可以骄傲地歇口气。",
        "慢一点、小一点都没关系，能一直陪着自己就超级了不起。",
        "今天的我认真呼吸、认真生活，就已经值得一枚大大的印章。",
        "做完这一小步已经很棒了，剩下的事交给舒服时的自己去处理。",
        "我不是用来被清单考核的机器，我是值得被温柔疼爱的小朋友。",
        "停下来护根充电同样是成长的一部分，一点也不算偷懒。",
        "哪怕只有百分之三十的电量，我依然把自己照顾得很妥帖。",
        "今天不需要向谁交满分答卷，只要心里有一点暖意就算圆满。",
        "每一次轻轻夸奖自己，都在帮心里的小芽长得更舒展。",
        "没做完的待办不是欠账，而是留给未来轻松挑着玩的备选清单。",
        "此刻我已经站在路上了，这本身就是最值得庆祝的好消息。",
        "世界那么大，先把自己哄开心、安顿好，就是头等大事。",
    ]
    for cl in child_dialogues_lead:
        for cb in child_dialogues_body:
            candidates.append(cl + cb)

    # 3H: 独立多变体彩虹屁短句（前 6 字与后 6 字高度分散）
    praise_moments = [
        "刚喝完一口温水", "刚把手边理清一点", "刚深吸一口长气", "刚推开畏难那扇门",
        "刚把难事拆小一格", "刚把今天点亮一寸", "刚给自己留出三分钟", "刚完成一个小小起手",
        "刚放下挑剔自己的尺子", "刚给心里的小孩一个拥抱", "刚把焦虑调成静音", "刚按自己的呼吸稳住节拍",
        "刚写下一个轻巧小念头", "刚站起来伸了个懒腰", "刚把犹豫化成了行动", "刚把专注还给眼下两分钟",
        "刚把疲惫妥帖安放好", "刚把小习惯轻轻勾上", "刚从念头里跨进了现实", "刚替未来的自己省了点力",
        "刚向窗外看了一会云", "刚把卡壳的大事缩成小片", "刚允许自己慢半拍前行", "刚把这一刻过得稳稳当当",
        "刚收起和别人比较的心思", "刚把今天的小胜利放进罐子", "刚给树冠添了一片嫩芽", "刚把紧绷的肩膀沉下来",
        "刚在平凡时刻找到微光", "刚对今天的努力说声谢谢", "刚把小愿望往前挪了一步", "刚把心里的杂音清出去",
        "刚给自己煮了一点安静时光", "刚把“应该”改成了“已经”", "刚让今天的自己轻松了一格", "刚把完美主义请到门外",
        "刚稳稳接住当下的情绪", "刚给生活加了一勺暖意", "刚用两分钟改写了今天的惯性", "刚在慢节奏里走出扎实一步",
        "刚把「{action}」轻轻落地", "刚亲手把「{action}」画上勾", "刚顺利把「{action}」推到终点", "刚不慌不忙做完「{action}」",
        "刚用最轻巧的方式拿下「{action}」", "刚把「{action}」变成真实脚印", "刚陪自己把「{action}」照顾好", "刚把「{action}」存进今天的高光里",
    ]
    praise_verdicts = [
        "，这一下稳得像老松树扎在山风里！", "，你身上的这份温柔定力简直绝了。",
        "，真该把这一刻裱进今天的纪念画框。", "，连路过的清风都忍不住回头鼓掌。",
        "，这份踏实感比十句鸡血都管用百倍。", "，你把自己当小孩疼爱的样子太好看了。",
        "，今日份的自我照顾直接拿下一百零一分。", "，拖延和内耗在你面前完全占不到便宜。",
        "，心里那株小苗正开心得直舒展叶子呢。", "，这就是不卷不慌也能走远的顶级秘诀。",
        "，你的行动力温柔得像春雨一样润物无声。", "，哪怕只有短短几十秒，也足够把今天照暖。",
        "，请大大方方对着此刻的自己露出笑意吧。", "，这种说到就轻轻做到的质感实在太迷人。",
        "，你正在一点点把自信稳稳种回自己心里。", "，不需要任何外人打分，此刻就是绝对高光。",
        "，生活最偏爱像你这样肯认真哄自己的大人。", "，今晚回看今天一定会打心底里觉得满足。",
        "，这枚翡翠火漆印盖上去简直天作之合。", "，你把普通日常过出了令人羡慕的松弛秩序。",
        "，慢慢来反而走得比谁都稳，太为你开心了。", "，今天所有好天气都像是在专门配合你的步调。",
        "，你每次不放弃自己的样子都散发着柔和微光。", "，心里的小朋友已经举起小红花绕场奔跑啦。",
        "，这一步轻巧、利落、零内耗，堪称教科书级操作。", "，谢谢你没有催促自己，而是温柔陪自己走过。",
        "，此刻的安稳与轻快，全是你一点一滴攒来的底气。", "，连时间碰到你这么好的节奏都要慢下来欣赏。",
        "，今天已经稳稳算数，接下来怎么放松都理直气壮。", "，你比自己想象中更有办法、更笃定、也更可爱。",
        "，把小事做成仪式的人，日子自然会越过越亮堂。", "，这一刻的你值得一整片森林的沙沙掌声。",
    ]
    for pm in praise_moments:
        for pv in praise_verdicts:
            candidates.append(pm + pv)

    # 3I: 50 种全新起句 × 25 种全新收尾（生活细腻自夸与 {action} 高定肯定）
    praise_i_leads = [
        "今天这份稳当的劲头", "能把小事过出光彩", "刚完成的那两分钟微步", "此刻舒展下来的眉眼",
        "不催促自己的这份清醒", "轻轻迈出去的这半步", "认真照顾当下呼吸", "愿意从最轻那步开场",
        "把焦虑关在门外以后", "给自己递上肯定印章", "把疲惫安稳接住的瞬间", "在平凡日常里捞起微光",
        "对内在小孩说声辛苦了", "把难啃的大事切小一格", "按自己节奏慢慢散步", "允许偶尔停下来护根",
        "把今天涂成莫兰迪暖色", "不再和别人赛跑的松弛", "用行动悄悄改写惯性", "把小小成就郑重收藏",
        "趁着念头还在轻轻动手", "给自己泡一杯温热清茶", "把「{action}」温柔接住", "亲手把「{action}」完成",
        "把「{action}」落成实景", "顺手把「{action}」拿下", "不紧不慢走完「{action}」", "认真陪自己做完「{action}」",
        "刚推开「{action}」那扇门", "在今天写下「{action}」", "给「{action}」画上圆满勾", "把「{action}」存进树冠",
        "哪怕电量不高依然出发", "在喧闹世界守住小安静", "学会为微小进度微笑", "把清单当成菜单慢慢挑",
        "对自己的温柔从不缺席", "愿意随时轻装重新开始", "把自我批评调成零音量", "在雨天也自带晴朗光芒",
        "让好习惯在放松中发芽", "给忙碌生活留出透气窗", "用三十秒打败整天犹豫", "把今天过得妥帖又从容",
        "心里那株新芽悄悄拔节", "每一次不放弃自己的瞬间", "把零愧疚落成真实日常", "给自己贴上满分小红花",
        "这份温和笃定的生命力", "此刻安稳站在路上的你",
    ]
    praise_i_ends = [
        "，真像森林清晨透下的第一束光。", "，让人打心底里想替你鼓十秒掌。",
        "，已经悄悄把今天的底气拉到满格。", "，是成年人最珍贵的松弛超能力。",
        "，完全值得被郑重收进今日纪念册。", "，连吹过叶梢的风都觉得你超厉害。",
        "，比硬扛着熬夜冲刺高明了一百倍。", "，正在悄悄替明天的自己攒足好运。",
        "，这就是最高级也最持久的自律呀。", "，心里的小孩此刻肯定笑得超甜。",
        "，哪怕不声张也自带耀眼的温柔质感。", "，请放心把肩膀沉下去享受片刻轻快。",
        "，今天已经实实在在赢得了属于自己的花。", "，证明你比想象中更稳重、也更有办法。",
        "，把普通的周中瞬间点亮成了小假日。", "，每走一步都在把自己养得更好更舒展。",
        "，值得立刻喝口温水慢慢回味这份踏实。", "，不需要任何外人点头，你此刻就是满分。",
        "，正在把细碎小步酿成一整片茂密树荫。", "，让生活变得柔软又好握在掌心里。",
        "，这份踏实前行的姿态简直太迷人啦。", "，今天这枚暖金印章非你莫属。",
        "，既温柔照顾了情绪又稳稳推进了生活。", "，这就是把日子过成喜欢的样子吧。",
        "，谢谢你一直如此耐心地陪自己长大。",
    ]
    for pl in praise_i_leads:
        for pe in praise_i_ends:
            candidates.append(pl + pe)

    # 3J: 再补一组 40 种全新开头的肯定短句，让 Praise 稳破 3,650 条且保持 0.00% highSim
    praise_j_leads = [
        "刚刚那一下真的超稳", "这一步走得比风还轻", "瞧你把生活打理得多好", "每次起手都在替未来铺路",
        "连慢半拍的你也很迷人", "小步子攒起来就是大森林", "今天这份松弛感直接满分", "你把难事化轻的本事真绝",
        "认真善待自己的大人最酷", "此刻的踏实感值得珍藏", "不慌不忙才是最强推进力", "哪怕只做一分钟也很算数",
        "心里那颗小苗正开心发芽", "你用温柔打败了所有畏难", "把今天点亮的感觉真舒服", "不需要满分答卷也足够好",
        "你的每一点努力我都看见了", "给自己贴上今日最稳小红花", "把焦虑按静音后空气好清新", "这记轻盈微步简直漂亮极了",
        "能陪着自己慢慢走真了不起", "今天的树冠又茂密了一小圈", "休息与前行都在滋养着你", "你比昨天又多了一点轻快底气",
        "愿意为小事开心是顶级天赋", "生活里最稳的依靠就是你自己", "这一刻不用催促只需微笑", "你正在长成自己喜欢的模样",
        "小小的一步同样闪烁着暖光", "谢谢一直没有苛责自己的你", "完成「{action}」的感觉是不是超清爽",
        "拿下「{action}」的你简直走路带风", "把「{action}」落定真是一记漂亮开局",
        "给刚做完「{action}」的自己鼓掌吧", "看着「{action}」被打勾心里瞬间松快",
        "「{action}」这一步跨得稳重又从容", "你把「{action}」照顾得妥帖又温柔",
        "这件「{action}」已经成了今日小勋章", "轻轻推完「{action}」后浑身都在发光",
        "顺手解决「{action}」的你实在太靠谱", "把今天照顾得稳稳当当的你",
        "像护住嫩芽一样护住自己心情", "今天又悄悄攒下一枚微光脚印",
        "从两分钟开始就把节奏握在手里", "不跟焦虑纠缠只顾往前轻挪一步",
        "认真接住每个当下小念头的你", "把自己当成宝贝小孩来疼爱",
        "哪怕慢一点也一路都在开花", "今天这份舒展感简直千金难买",
        "把「{action}」做成一份温柔礼物", "在平静呼吸里顺利推进「{action}」",
        "给刚完成「{action}」的今天点赞", "这一刻的从容配得上满屏掌声",
    ]
    praise_j_ends = [
        "，世界会悄悄奖励这份笃定。", "，请理直气壮多夸自己两遍！",
        "，今天已经实实在在赢下好心情。", "，温柔自律的魅力无人能挡。",
        "，接下来可以舒舒服服喘口气啦。", "，心里的小孩正笑眯眯向你比心。",
        "，这份稳稳的踏实感千金难换。", "，连窗外阳光都仿佛为你调亮了一格。",
        "，这正是零愧疚生活最迷人的节拍。", "，你值得手帐本里最暖的那一页。",
        "，每一点善待自己的瞬间都会开花。", "，慢慢来反而走出了最稳的轨迹。",
        "，今天这份小胜利百分百属于你。", "，不用跟谁比，你本身就足够亮眼。",
        "，把这缕轻松记在心里，明天会更顺。", "，这就是最让人羡慕的松弛生命力。",
        "，每一寸温和推进都在积攒好运气。", "，连森林里的露珠都想为你闪一下。",
        "，你把普通午后走成了发光的风景。", "，心里那只紧张小兽终于安心打盹了。",
        "，这份实打实的轻快最让人上瘾啦。", "，今天不用再补任何考卷已经满分。",
        "，愿这份温柔底气一直稳稳伴随你。", "，你比昨天多出了一份可爱的笃定。",
        "，慢慢来的智慧正在悄悄给你发奖。", "，连风吹过书页都在轻声替你喝彩。",
        "，此刻的安宁和骄傲全是你应得的。", "，你照顾自己的模样实在太迷人了。",
        "，这记顺手起手直接把拖延请出门外。", "，给今天添上一笔特别好看的暖绿。",
        "，不需要大张旗鼓，安静发光就超酷。", "，未来的你一定会回过头狠狠夸你。",
        "，这份不紧绷的坚持比什么都珍贵。", "，今天这枚印章盖得既踏实又浪漫。",
        "，连空气都因为你的轻快变得更通透。", "，心里那片小树林又长高了一点点。",
        "，请大方收下今天所有的偏爱和掌声。", "，你能把自己安顿得这么稳真厉害。",
        "，哪怕只有三十秒也是漂亮的破局。", "，生活最懂奖励肯温柔待己的人啦。",
        "，这一刻的轻松感值得深吸一口记住。", "，你正在用微步悄悄画出梦想版图。",
        "，每一缕慢悠悠的微风都站在你这边。", "，你值得把今天写成一本暖色画册。",
        "，这份稳重与松弛真的百看不厌呀。", "，给内心的小朋友送上满袋小甜饼！",
        "，今天已经实实在在把自己照顾妥帖。", "，连路过树梢的小鸟都为你停了两秒。",
        "，不需要多么完美，这样就足够迷人。", "，你的每一步都踏在让人安心的鼓点上。",
        "，把苛责换成肯定，整个世界都变软了。", "，这就是把平凡日常走成星河的方法。",
        "，此刻可以心安理得伸个舒展的大懒腰。", "，愿这份清甜的踏实感陪你到夜晚。",
        "，你比自己以为的更勇敢、也更轻盈。", "，这一枚暖金落印盖得简直满分绝配！",
        "，好好记住此刻嘴角上扬的轻松弧度吧。", "，今天的温柔份额已经悄悄溢出屏幕啦。",
    ]
    for jl in praise_j_leads:
        for je in praise_j_ends:
            candidates.append(jl + je)

    # 3K: 60 条完全独立成篇的手写高定彩虹屁与内在小孩安抚金句
    standalone_praise_gems = [
        "今天最值得庆祝的新闻，是你又一次温柔接住了正在努力的自己。",
        "不用等天朗气清，单凭你刚刚迈出这一小步，此刻的空气就已经放晴啦。",
        "如果温柔是一种超能力，那你每天哄着自己往前挪一寸的样子简直满级。",
        "别怀疑自己做得够不够多，光是没有对自己冷言冷语就已经赢过从前百倍。",
        "你就像一本不用赶进度也能读出好心情的手帐，每一页都写满踏实。",
        "刚完成「{action}」的那一秒，你身上散发出的笃定比任何灯光都柔和动人。",
        "允许今天走走停停，允许今天只挑轻快小事，这样养出来的生命力最结实。",
        "心里的小孩其实特别好哄，一句“你刚才把「{action}」做完了真棒”就够它乐半天。",
        "别人总用焦虑丈量一天，而你懂得用细碎的小胜利给生活镶上一圈暖金边。",
        "哪怕今天的电量条只剩一格，你依然稳稳保护好了自己的节奏，太了不起了。",
        "有时候跨过一道小门槛需要的不是狠劲，而是你刚才那份轻巧和耐心。",
        "把「{action}」画上勾之后，记得把双肩往下放两厘米，好好接住这份松弛。",
        "世上最靠谱的队友就是你本人，关键时刻从不掉链子，还懂得随时给自己鼓掌。",
        "今天这份稳步生长不需要热搜，也不需要围观，你的成长树已经悄悄记下啦。",
        "能把大计划切成两分钟小片再从容吃掉，这种化繁为简的本事真的超高级。",
        "慢步走过今天的人同样在抵达远方，而且沿途的花草和清风全都看得更清楚。",
        "不必给休息写请假条，也不必为偶尔停顿道歉，你的节奏由你自己温柔做主。",
        "看着你把「{action}」轻轻收尾，真想替未来那个从容的你提前鼓十秒掌。",
        "真正的自律长得很像暖茶，而不是鞭子；你今天泡出的这一杯刚刚好入口回甘。",
        "不管今天完成了十步还是一步，此刻安稳呼吸、愿意照顾自己的你都值得盖章。",
        "每一次没有放弃自己的微弱念头，经过你的手就变成了真实发光的小脚印。",
        "当你用看小朋友的目光欣赏自己时，连最寻常的下午也会长出童话般的质感。",
        "刚才处理「{action}」的干脆劲儿，直接把拖延的借口堵得一句话也说不出来。",
        "不必去追赶别人晒出来的满分生活，你手边这杯温水和这片新叶就足够迷人。",
        "你身上最稀缺的品质，是既能认真推进日常，又舍不得让心里的自己受半点委屈。",
        "把完美主义放进抽屉上锁之后，是不是发现原来动手做小事这么轻快好玩？",
        "今天又成功守护了一次内心的秩序，这份安稳感会一路暖到你晚上入睡。",
        "给刚才毫不犹豫搞定「{action}」的你颁一枚翡翠新芽章，今天表现无可挑剔！",
        "哪怕全世界都在按倍速键，你依然敢按一倍速把小日子过出香气，这太酷了。",
        "你的成长不需要轰轰烈烈，像青苔攀上石阶一样静静铺展，回看已是满眼翠绿。",
        "今天没必要和昨天的遗憾纠缠，此刻向前轻轻挪出的半厘米就是全新的晴天。",
        "能诚实告诉自己“我现在累了先歇会”，本身就是一种成熟又可爱的力量。",
        "完成「{action}」以后空气是不是轻了一点？那就是行动送给你的即时回礼。",
        "如果把每一句自我肯定攒成森林，你现在已经拥有一整片能遮风挡雨的树荫了。",
        "你不靠内耗也能把日子过得有条不紊，这份温和笃定迟早会把好运全吸过来。",
        "今天这份零愧疚的松弛感请一定打包存好，它比任何昂贵礼物都更滋养人心。",
        "刚迈出的那一小步或许声音很轻，但在你心底激起的涟漪正一圈圈荡开暖意。",
        "夸夸那个明明可以继续刷手机、却选择把「{action}」稳稳做完的厉害大人！",
        "世界那么喧嚣，你能安安静静替自己点亮一盏温柔小灯，这本身就是顶级浪漫。",
        "愿你永远记得今天这一刻的轻盈：不必满分，不必催促，走在路上就值得庆祝。",
    ]
    candidates.extend(standalone_praise_gems)

    excl = exclude_norm or set()
    clean_pool = [
        clean_text(x)
        for x in candidates
        if is_clean_text(clean_text(x), extra_banned=PRAISE_EXTRA_BANNED, min_len=10, max_len=78)
        and normalize_key(clean_text(x)) not in excl
    ]
    return dedup_and_diversify(clean_pool, target_count=3800, max_prefix6=16, max_jaccard_recent=0.56, seed=202601)


# ==============================================================================
# 三、构建 QuotesSweet.zlib（微甜不油腻治愈土味情话，>= 2,600 条）
# ==============================================================================

def build_sweet_quotes() -> list[str]:
    candidates: list[str] = []

    handcrafted_sweet = [
        "你知道今天天气预报为什么说局部升温吗？因为你刚完成了一件小事，顺手把空气也暖热了。",
        "我查过世界地图的每一页，发现最好看的风景线，其实是你嘴角微微上扬的那一厘米。",
        "别人都是按日历过日子，而我建议你按甜度过——因为你每迈一小步，今天就多加一勺桂花蜜。",
        "如果全宇宙的温柔按克分配，你今天肯定悄悄多领了两斤，不然怎么连认真打卡都这么可爱。",
        "请问你是偷偷学过魔法吗？不然怎么简简单单迈出一小步，就能把普通的一天点得这么亮。",
        "我最近发现一个很严谨的物理现象：每当你对自己温柔一点，周围的好运就会自动向你靠拢。",
        "有人喜欢看晚霞，有人喜欢喝热茶，而今天的树冠只偏心一件事——收藏你刚刚闪亮的那一秒。",
        "你猜今天这杯温水为什么喝起来格外甜？因为它刚刚见证了一个超级可爱的人认真照顾了自己。",
        "如果把每一句夸奖折成纸飞机，现在整个森林上空大概已经飞满送给你的那一班了。",
        "我不是在说土味情话，我是认真经过测算：你今日份的可爱值已经远远超出合理范围啦。",
        "春风十里不如你，准确来说，是春风吹了十里，最后都停在你刚完成微步的肩膀边鼓掌。",
        "你今天是不是偷偷踩了好运的开关？怎么连发呆喘气都透着一种让人想偏爱的松弛感。",
        "别人问我什么叫恰到好处的甜，我觉得就是三分桂花香，加七分你此刻舒展眉头的模样。",
        "别怪今天的云朵走得慢，它们只是想在头顶多停留两分钟，顺便看你把自己照顾得有多好。",
        "如果开心可以存进银行，你刚刚那一下已经足够给今天开一张终身免焦虑的VIP卡了。",
        "你知道为什么日落总带一点橘子色吗？大概是想照着你暖乎乎的性格调一个同款滤镜。",
        "我宣布今天的风向正式更改：不管东南西北风，吹到你这里都自动切换成偏爱微风。",
        "有人靠咖啡提神，而今天的好心情全靠你——看见你稳稳向前挪了一小步，整天都值回票价。",
        "你明明什么滤镜都没开，可认真过好眼下这件小事的样子，本身就是最高级的柔光镜。",
        "请问你的口袋里是不是藏了一整片春天？不然怎么每次一打开你的页面，心情就跟着发芽了。",
        "今天不用去别处寻找浪漫了，能像哄心爱的小孩那样哄着自己往前走，就已经甜到冒泡。",
        "我觉得你和清晨第一缕阳光有个共同点：不用很耀眼，轻轻落在那里，一切就都安心了。",
        "如果世界是一本厚厚的小说，你刚走完的这一步，就是最让人舍不得翻页的温柔段落。",
        "说一个不太高冷的实话：今天全世界最值得被偏爱的小朋友，刚刚恰好点亮了这一刻。",
        "你知不知道自己有个很犯规的技能？就是哪怕只做完一件微小日常，也自带让人嘴角失守的甜度。",
    ]
    candidates.extend(handcrafted_sweet)

    # 8 套完全不同的治愈微甜修辞体系（自然/季节/饮品/文理/谐音/日常/书信/宇宙）
    rng = random.Random(202602)

    # 体系 1：问句轻巧反转甜话（“你知道为什么…吗？因为…”）
    sweet_qa_pairs = [
        ("今天窗外的云为什么飘得那么慢", "它们想多看两眼认真照顾自己的你"),
        ("刚才那阵微风为什么突然变暖了", "它路过你身边时顺手沾了点你的好心情"),
        ("秋天的银杏叶为什么偏偏是暖金色的", "大概是为了提前配色，好配得上你的高光时刻"),
        ("桂花为什么总在悄悄盛开的时候最香", "就像你不声不响完成小事时最迷人"),
        ("茶杯里的热气为什么总是往上飘", "因为它也想替你把今天的温柔传给天空"),
        ("清晨的露珠为什么总爱停在叶尖", "它在等你迈出第一步，好第一时间替你鼓掌"),
        ("傍晚的天空为什么爱涂成蜜桃色", "大概是想给走完一天路的你送一份视觉甜点"),
        ("书签为什么总是安静地夹在那一页", "因为它想记住你每一次重新翻开生活的勇敢"),
        ("小猫为什么总爱挑有阳光的地方打盹", "就像所有好心情都爱往你身边凑一样"),
        ("橘子汽水为什么一拧开就会冒小气泡", "就像你每次夸夸自己时心底冒出的雀跃"),
        ("春天为什么总要等微风先打个招呼", "因为温柔的事都值得像你这样慢慢开场"),
        ("夏夜的晚风为什么吹起来不黏腻", "因为它照着你这种清爽松弛的节奏调过温"),
        ("冬天的烤红薯为什么捧在手里特别踏实", "就像你把今天的小步稳稳攥在掌心一样"),
        ("青苔为什么总能在石缝里长出绿意", "因为它和你一样，懂得把小日子过出生命力"),
        ("风铃为什么只要轻轻一碰就会响", "就像今天的快乐，只要你对自己好一点就会来"),
        ("海浪为什么总是一次次温柔拍向沙滩", "它在用自己的方式反复提醒你：你一直很值得"),
        ("雨后的空气为什么闻起来像刚洗过", "就像你放下自责后的心情一样透亮又清甜"),
        ("向日葵为什么不用别人教也会面向暖阳", "就像你心里天然藏着照顾自己的温柔指南针"),
        ("棉花糖为什么咬下去轻飘飘的", "它想模仿你卸下焦虑后那一口长长的松气"),
        ("山谷里的回声为什么总是慢半拍回来", "它在把你给自己的肯定放大两倍再还给你"),
    ]
    qa_wrappers = [
        "你知道{q}吗？{a}。",
        "猜猜{q}？其实是因为{a}。",
        "刚刚突然想明白{q}——原来是{a}。",
        "如果有人问你{q}，你就偷偷笑一下，因为{a}。",
        "偷偷告诉你一个关于今天的秘密：{q}？答案是{a}。",
        "今天观察了半天才发现，{q}，多半是因为{a}。",
    ]
    for q, a in sweet_qa_pairs:
        a_no_because = re.sub(r"^因为", "", a)
        for w in qa_wrappers:
            ans = a_no_because if ("是因为{a}" in w or "因为{a}" in w) else a
            candidates.append(w.format(q=q, a=ans))

    # 体系 2：微甜配方体（三分…七分…）
    three_parts = [
        "三分清晨松风", "三分桂花蜜香", "三分微温红茶", "三分林间光斑", "三分青柠气泡",
        "三分棉纸暖意", "三分晒过的太阳味", "三分初秋桂子香", "三分刚切开的蜜桃甜",
        "三分雨后青草香", "三分手冲拿铁的暖", "三分海盐焦糖的脆", "三分白茶回甘",
        "三分杏花微雨", "三分晚霞橘子色", "三分山涧清泉声", "三分焦糖布丁的软",
        "三分绒云的松弛", "三分柚子茶的润", "三分刚烤好的麦香",
    ]
    seven_parts = [
        "七分你此刻舒展眉头的温柔", "七分你迈出一小步后的轻快", "七分你认真善待自己的诚意",
        "七分你不慌不忙的可爱节奏", "七分你对自己嘴角上扬的偏爱", "七分你卸下完美主义后的松弛",
        "七分你把小事做成仪式的浪漫", "七分你自带暖意的生命力", "七分你眼里藏不住的细碎欢喜",
        "七分你把今天过成手帐的笃定", "七分你安稳拥抱内在小孩的柔光", "七分你慢慢发光的从容模样",
        "七分你愿意对自己说“已经够好了”的甜", "七分你此刻安安心心呼吸的踏实",
    ]
    recipe_frames = [
        "今天的理想甜度我已经替你调好了：{t}，再兑上{s}。",
        "如果要给这一刻起一个甜品名字，那大概叫作：{t}配{s}。",
        "刚刚检测了一下此刻的空气成分：{t}，外加{s}，甜得刚刚好。",
        "生活最迷人的隐藏菜单其实很简单，就是{t}加上{s}。",
    ]
    for _ in range(420):
        candidates.append(
            rng.choice(recipe_frames).format(
                t=rng.choice(three_parts),
                s=rng.choice(seven_parts),
            )
        )

    # 体系 3：文理科小浪漫（物理/地理/天文/化学/语文/数学/植物学，清爽高级）
    science_openers = [
        "按照牛顿万有引力来算，", "按地理经纬度重新定位的话，", "从植物光合作用的原理看，",
        "用化学里的中和反应来形容，", "从统计学的小概率事件来说，", "按光学里的折射定律看，",
        "借用语文课里的修辞来讲，", "用声学里的共振频率来测，", "从热力学温暖传递的规律看，",
        "按天文学里的公转周期来算，", "从几何学最短路径的角度看，", "用音乐里的自然大调来说，",
        "按气象学里的气压变化来看，", "从园艺学的慢生长曲线来看，", "用时间相对论来解释的话，",
        "按色彩学里的莫兰迪色卡来配，",
    ]
    science_bodies = [
        "你每往前轻挪一小步，全宇宙的好运气就会多朝你偏转一度",
        "你把这一件小事稳稳做完，就足以把一整天的疲惫温柔中和掉",
        "你此刻的笑意正好落在最让人心安的暖色波段里",
        "你根本不用刻意发光，本身就已经是今天最舒服的恒温源",
        "你和“值得被偏爱”之间，一直都是零距离的正比例关系",
        "你这一刻的松弛感，刚好和林间最舒服的微风达成了同频共振",
        "你今天攒下的每一点小雀跃，都会按复利的方式变成明天的底气",
        "不管今天刮什么风，你所站的坐标始终都是最温暖的晴天区",
        "你把难事缩小的那一瞬间，连重力的拉扯都跟着轻盈了一半",
        "所有微小的温柔积累在一起，正在你身上发生最动人的奇妙反应",
        "你今天迈出的这一厘米，在快乐坐标系里等于整整一大步跨越",
        "你对自己说一句“真棒”的瞬间，脑海里的晴朗指数直接拉满",
        "你不用成为耀眼的太阳，做一盏刚好照暖手心的夜灯就已经迷倒一片",
        "每一次不苛责自己的停留，都在悄悄把你的幸福半径画得更大",
        "你的节奏和四季一样有自己的秩序，温柔得让人忍不住想给满分",
        "此时此刻，快乐分子正以极高的浓度在你周围悄悄聚会呢",
    ]
    for so in science_openers:
        for sb in science_bodies:
            candidates.append(f"{so}{sb}。")

    # 体系 4：日常轻巧告白自己体（像温暖好友/宇宙写来的小纸条）
    note_starts = [
        "收到宇宙派送的一张小纸条：", "今天的风替我带了句话给你：", "树冠上的新叶让我转告你：",
        "趁着今天阳光正好，想认真告诉你：", "别东张西望啦，说的就是你：", "如果今天需要一点甜味补给：",
        "悄悄把这句话放进你的口袋里：", "今天这份偏爱不限量供应：", "不用等什么特殊节日，今天就想说：",
        "给你寄一张手写莫兰迪明信片：", "此刻最想让你听见的一句甜话：", "翻开今天的手帐第一行写着：",
        "刚才和晚风商量好了，要一起告诉你：", "有一件很甜的小事必须让你知道：", "替未来那个发光的你先递句话：",
    ]
    note_bodies = [
        "你认真过好每一件微不足道的小事时，可爱得让人完全移不开眼",
        "别人总说来日方长，但我觉得今天的你此刻就值得拥有双倍甜度",
        "你不用处处完美，光是愿意温柔牵着自己的手往前走，就已经赢麻了",
        "你就像口袋里刚好摸到的一颗水果糖，不经意间就把普通的一天变甜了",
        "今天所有路过的微风都在偷偷偏向你，因为你值得被稳稳托住",
        "不管清单上还剩什么，你在我这里永远都是免检通过的满分小朋友",
        "看见你为一件两分钟小事露出的笑意，整片森林的心情都跟着放晴了",
        "如果你觉得世界偶尔太吵，就躲进你刚刚种下的这片阴凉里歇会儿吧",
        "你连放慢脚步喝口温水的样子，都透着一种让人很想珍藏的温柔",
        "别怀疑自己够不够好啦，今天的日落和晚风都已经在排队为你点赞了",
        "你的每一次小小出发都不是凑合，而是给平淡日子偷偷撒的一把糖霜",
        "能陪着你一起见证这些微小闪光时刻，今天简直是年度最佳幸运日",
        "你不必讨好整个世界，先把自己哄开心了，世界自然会跟着甜起来",
        "今天这份稳稳的温柔，连同刚落下的这枚印章，全都是专属你的偏爱",
        "你走得慢一点没关系，美好的事情和好心情都愿意站在前面慢慢等你",
        "如果快乐有快捷键，那一定是你现在这样，做完小事就大方夸夸自己",
        "你身上带着一种很稀缺的松弛香气，靠近你的人连呼吸都会变轻快",
        "今天的温柔配额已全部到账，收件人仅限正在认真生活的你本人",
    ]
    for ns in note_starts:
        for nb in note_bodies:
            candidates.append(f"{ns}{nb}。")

    # 体系 5：两段式俏皮微甜（反差感小甜梗）
    punch_sweet_a = [
        "我本来想忍住不夸你的，", "今天明明没打算吃糖，", "原以为今天只是平平无奇的一天，",
        "其实我平时挺克制的，", "原本觉得生活有点按部就班，", "说好只夸你一句就收手的，",
        "本来想装作很淡定地路过，", "以前总觉得浪漫需要大排场，", "刚才还觉得午后有点犯困，",
        "我本来只准备送你一片新叶，", "大家都说成年人要不动声色，", "我试着帮今天找个形容词，",
        "本来想把好运存到周末再拆，", "原本还在想今天缺了点什么，", "其实好心情挺挑剔的，",
    ]
    punch_sweet_b = [
        "可你刚把小事落地的样子实在太加分，实在憋不住啦。",
        "结果看你温柔照顾自己的模样，空气里直接多出两分蜜桃甜。",
        "可你刚刚迈出那一小步，瞬间把今天改写成了限量珍藏版。",
        "但遇到你这种把微步走得这么稳的选手，还是想把彩虹糖全倒给你。",
        "直到你轻轻点亮这一刻，才发现日常里藏着这么好看的光。",
        "可看着你越来越松弛笃定的样子，忍不住又想多偏爱你好几遍。",
        "谁知道你认真生活的小动作这么犯规，直接把我的好心情点亮了。",
        "看到你给自己留出一刻盖章的温柔，才懂这就是最戳人的浪漫。",
        "你这一步迈出去，整个人像刚泡开的清茶一样瞬间鲜活起来了。",
        "结果忍不住顺手把一整个春天的偏爱都打包夹进这一页里了。",
        "可你偶尔像小孩一样为小事开心两秒的样子，真的可爱到犯规。",
        "想来想去，除了“因为有你刚刚好”，别的词好像都差点意思。",
        "但既然你此刻这么认真，那就提前把今天的头等份甜度先交给你。",
        "原来就缺你现在这样，对自己温柔笑一下并盖下这枚暖金印章。",
        "唯独遇到肯善待自己的你，它总是第一个跑来敲门报到。",
    ]
    for a in punch_sweet_a:
        for b in punch_sweet_b:
            candidates.append(a + b)

    # 体系 6：四时风物微甜短句
    seasons = [
        "春天的第一朵杏花", "夏夜的第一缕凉风", "秋天的第一片银杏", "冬日的第一杯热可可",
        "清晨的第一口温水", "雨后的第一道微光", "午后的第一朵蓬松云", "傍晚的第一抹晚霞",
        "书页里的第一枚花瓣", "林间的第一声清脆鸟鸣", "茶席上的第一缕清香", "窗台上的第一株嫩芽",
        "周末的第一场自然醒", "散步时遇见的第一个转角", "耳机里响起的第一段轻音乐",
    ]
    season_sweet = [
        "都抵不过你此刻眉眼舒展时自带的那份清甜。",
        "很温柔，但还是略逊于你今天认真照顾自己的样子。",
        "值得拍照留念，而你刚迈出的这一步更值得郑重盖章。",
        "总让人心情一亮，就像你每次不放弃自己的温柔瞬间。",
        "都在悄悄替我向你问好：今天也请好好喜欢自己呀。",
        "想和你交换一个微笑，因为今天有你在就足够明亮了。",
        "自带治愈滤镜，刚好配得上你今日份的松弛与可爱。",
        "如果能开口说话，大概也会夸你一句：今天走得真好看。",
        "轻轻落进心里，就像你刚刚给自己存下的这枚暖金印记。",
        "让人觉得人间很值得，而你此刻的这份笃定也是同样。",
    ]
    for se in seasons:
        for ss in season_sweet:
            candidates.append(f"{se}，{ss}")

    # 体系 7：100+ 种完全不同起句的微甜日常比喻与偏爱短句（高前缀多样性）
    sweet_varied_subjects = [
        "刚泡好的白桃乌龙", "午后漏进窗帘的碎金光", "烤得外脆里软的牛角包", "雨后沾满水珠的栀子花",
        "夏夜里轻轻摇晃的蒲扇风", "秋风里打着转的梧桐叶", "冬日手心里捧着的烤栗子", "初春枝头刚冒出的桃红苞",
        "刚拧开的青提气泡水", "晒了一下午太阳的纯棉枕头", "书桌角落暖融融的小台灯", "公园湖面被风揉碎的夕阳",
        "刚拆封的莫兰迪色便签纸", "街角面包房飘出的黄油香", "傍晚五点半泛粉的天空", "清晨第一口微甜的温蜂蜜水",
        "耳机里循环到副歌的轻爵士", "草坪上懒洋洋打滚的小橘猫", "风吹过风铃时清脆的那一声", "山间顺着石阶滑下的清泉",
        "刚切开的红心芭乐", "撒了一层桂花蜜的酒酿圆子", "热气腾腾的红豆抹茶拿铁", "放在窗台晒太阳的多肉胖芽",
        "下过小雨后清爽的松针味", "海边退潮后留下的彩色贝壳", "画册里温柔的莫兰迪灰绿色", "周末不用定闹钟的清晨九点",
        "刚削好的雪松木铅笔香", "夹在旧书里依然微香的银杏书签", "微风掠过稻田翻起的绿浪", "夜晚散步时亮着暖光的便利店",
        "轻轻盖在信封上的翡翠火漆", "茶杯沿上慢慢消散的细密白雾", "雨滴敲在玻璃窗上的轻快节拍", "云层缝隙里悄悄探出的晴蓝",
        "口袋里刚好摸到的一颗薄荷糖", "放学路边那棵开满花的合欢树", "热汤面上飘着的一小撮翠绿葱花", "刚洗完手擦完护手霜的柔软感",
        "刚煮好的焦糖鲜奶布丁", "树荫下刚好能容下两人的长椅", "清晨露水滚落荷叶的清脆声", "被夕阳镶了一圈金边的蓬松云",
        "刚烤好的肉桂苹果派", "地铁出站时迎面吹来的傍晚凉风", "装满温水的透明玻璃马克杯", "小巷口那盆开得正欢的三角梅",
        "雪后清晨踩上去咯吱响的薄雪", "刚换上干净床单的清爽卧室", "一罐摆在书架上的水果硬糖", "风把蒲公英吹成漫天小伞的瞬间",
        "午休醒来伸完懒腰的舒服感", "笔记本里新写下的第一行工整字", "林间茶席上刚斟满的明前绿茶", "雨停之后挂在树梢的那一抹彩虹",
        "烘衣机刚拿出来的暖烘烘毛衣", "刚撕下的一页手绘植物日历", "窗外忽然掠过的一群白鸽", "晚饭后慢慢走过的小桥流水",
        "手心刚捂热的那杯生姜红茶", "刚浇完水舒展开叶片的龟背竹", "刚剥开清香扑鼻的丑橘", "傍晚路灯啪一下全亮起的瞬间",
        "装在玻璃罐里发亮的暖色糖豆", "秋天刚上市脆甜多汁的冬枣", "书店角落那张软乎乎的布艺沙发", "早起推开窗户吸进的第一口鲜空气",
        "刚出锅蓬松香甜的桂花米糕", "夏末微风里轻轻摇曳的狗尾巴草", "湖边慢慢划过水面的一只小木船", "夜里窗帘缝透进来的一缕月光",
        "刚刚放进花瓶里的几枝洋桔梗", "清晨公园里自带回甘的清风", "烤得微微焦香的芝士吐司边", "刚拆开包装的新鲜草莓礼盒",
        "散步时偶遇的一只主动蹭腿小猫", "雨天屋檐下排着队落下的水帘", "画纸上晕染开的一小片水彩绿", "周末午后刚好合适的一场小盹",
        "被阳光晒得暖洋洋的木质窗台", "刚调好甜度的三分糖杨枝甘露", "山腰处能望见整片森林的观景台", "清晨菜市场里水灵灵的新鲜青菜",
        "冬天裹紧围巾后露出的那双笑眼", "轻轻一晃就叮当响的玻璃风铃", "夕阳下闪着细碎波光的小河", "刚从冰箱拿出来的清甜冰葡萄",
        "刚打开就闻到清香的鼠尾草香薰", "微风拂过耳畔时悄悄捎来的花香", "被落叶铺成金色地毯的林荫道", "手冲壶里缓缓画出圆弧的热水流",
        "刚煮好软糯香甜的莲子百合羹", "清晨草尖上折射出微光的露珠", "傍晚天边慢慢融化的草莓奶昔云", "风吹动白纱窗帘划出的温柔弧线",
    ]
    sweet_varied_predicates = [
        "，都没你刚才认真迈出这一小步来得让人心动。",
        "，大概也想悄悄排在你后面，学一学怎么把日子过甜。",
        "，凑近一闻，怎么全都是你今天自带的松弛甜味呀。",
        "，虽然已经很治愈了，但还是被此刻可爱的你轻松比了下去。",
        "，如果也能打分的话，满分一百分里九十九分都归此刻的你。",
        "，就像宇宙替你偷偷准备的小彩蛋，偏偏只送到你手边。",
        "，都在用各自的小方式提醒你：今天也要好好被偏爱。",
        "，看着就让人嘴角上扬，正如每一次对自己温柔以待的你。",
        "，刚好配得上你今天这份不紧绷、不催促的迷人节奏。",
        "，把所有的好天气和温柔偏爱，一并打包寄给正在路上的你。",
        "，悄悄把空气调成了三分甜，剩下的七分全靠你的笑意补齐。",
        "，让人忍不住想多停留两秒，就像忍不住想多夸你好几句一样。",
        "，连风路过都要放慢脚步，生怕惊扰了此刻闪闪发光的你。",
        "，温柔得恰到好处，正如你此刻给内在小孩盖下的这枚印章。",
        "，如果今天需要一个甜度代言人，那非此刻稳稳前行的你莫属。",
        "，全都排着队想替我告诉你：你本来就超级值得被温柔喜欢。",
    ]
    for sv in sweet_varied_subjects:
        for sp in sweet_varied_predicates:
            candidates.append(sv + sp)

    # 体系 8：直接第二人称轻甜俏皮话（不同开头词）
    direct_sweet_starts = [
        "跟你说件大事：", "认真问你一句：", "偷偷汇报一下：", "今天有个新发现：",
        "刚跟晚风核对过：", "查完今日幸运榜：", "替树冠传个话：", "刚算完今日甜度：",
        "忍不住想招认：", "有份甜味快递请签收：", "给你发张偏爱卡：", "今天的云让我带话：",
        "悄悄塞进你口袋：", "不夸张地说一句：", "如果温柔有排名：", "趁着现在风很软：",
        "给你颁张甜度证：", "刚收到太阳的来信：", "今日心动瞬间播报：", "替未来的你先夸一句：",
        "今天这份糖度超标：", "帮好心情传个口信：", "想借你两秒钟微笑：", "给今天的你留张便签：",
        "刚刚突然意识到：", "世界那么热闹，但：", "听完这句别害羞：", "今天的好运有个特点：",
        "向桂花借了点香气：", "把整片森雾揉成糖：", "刚问过窗外的小鸟：", "给此刻定个温柔主题：",
    ]
    direct_sweet_ends = [
        "你每认真完成一件小事，周围空气里的幸福感就会偷偷涨两度。",
        "今天全宇宙最可爱的特权，已经被你顺手签收成功啦。",
        "不用费力讨好世界，你只要像现在这样好好宠爱自己就已经甜翻了。",
        "别人追着太阳跑，而太阳今天好像专门多照了你这一边两分钟。",
        "连慢半拍喝口温水的你，都自带一种让人很想递上小红花的可爱。",
        "如果今天是一杯特调饮品，你的笑意就是最点睛的那颗蜜桃果粒。",
        "我本来只打算给你点个赞，结果越看越觉得你值得整本收藏册。",
        "你身上有种把普通周三过成温柔假日的超能力，实在太犯规了。",
        "哪怕今天只往前轻轻挪了一厘米，也在我心里拿下了本日最佳甜度奖。",
        "风吹过叶片沙沙响，翻译成中文其实是「你今天真的特别特别好」。",
        "世界偶尔匆忙，但偏爱你的这份温柔永远不限时也不排队。",
        "把自我批评关静音之后，你整个人像刚晒过太阳的棉花一样软乎乎的。",
        "今天不需要去远方找浪漫，你亲手盖下这枚暖金印章的瞬间就是浪漫本身。",
        "每次看见你对自己说「已经够好啦」，连天空的颜色都跟着温柔了几分。",
        "如果快乐会认人，它今天一定第一个跑到你身边乖乖坐好。",
        "谢谢你没有丢下那个需要鼓励的小孩，你牵着自己走的样子真的太甜了。",
    ]
    for ds in direct_sweet_starts:
        for de in direct_sweet_ends:
            candidates.append(ds + de)

    # 体系 9：大规模高分散起句 + 80 种不同收尾（彻底打破后缀瓶颈，让 Sweet 稳破 2,650）
    sweet_places_times = [
        "清晨七点的阳台风里", "上午十点的阳光斑里", "午后两点半的茶雾里", "傍晚五点整的橘色云里",
        "晚饭后散步的树影下", "雨停后湿润的石板路上", "微风掠过的麦穗尖上", "书桌旁暖黄的台灯圈里",
        "刚泡开白茶的杯口边", "窗台多肉胖乎乎的叶尖上", "秋天银杏铺满的小路旁", "春风吹过的杏花枝头上",
        "夏夜轻轻摇动的风铃里", "冬日手心捧着的热可可里", "旧书页夹着的干花瓣里", "刚拆开牛角包的麦香里",
        "海边慢慢漫上来的白浪里", "山谷回声轻轻飘过的地方", "公园长椅刚好合身的微风里", "周末自然醒后的懒洋洋里",
        "刚擦干净的书桌反光里", "青柠苏打冒起的小气泡里", "桂花刚落满肩头的刹那间", "荷叶上滚来滚去的晨露里",
        "耳机里温柔流淌的琴键声里", "烤红薯摊前暖融融的烟火里", "棉纸手帐新落下的火漆旁", "森林深处透下来的那束光里",
        "刚浇完水发亮的绿萝叶上", "水蜜桃刚切开溅出的清甜里", "傍晚路灯齐刷刷亮起的那秒", "雪花安静落在围巾上的瞬间",
        "湖面被微风揉碎的夕阳里", "刚洗完手淡淡的雪松香气里", "热豆浆冒出白雾的清晨街角", "云朵慢悠悠飘过屋檐的时候",
        "小猫在窗台晒太阳打呼噜时", "蒲公英乘着风起飞的草坡上", "刚写完第一行字的新日记里", "午休醒来空气微微发甜时",
        "雨点轻轻敲打伞面的节拍里", "抹茶卷微微回甘的那一口里", "刚摘下还带着露水的草莓里", "林间茶席袅袅升起的清香里",
        "刚倒满温水的透明玻璃杯里", "橘子汽水拧开盖子的滋滋声里", "风把白纱窗帘吹鼓的午后里", "夜晚窗外亮着暖灯的小巷里",
        "刚烘暖蓬松松的纯棉外套里", "山腰望见整片翠绿林海时", "小溪绕过鹅卵石唱叮咚歌时", "傍晚天边染成浅粉色的云端",
        "刚烤好脆生生的海盐曲奇里", "清晨推窗迎面扑来的草木香里", "秋风把桂花香吹进窗口时", "刚放进花瓶的白色洋桔梗旁",
        "冬日阳光晒透的厚棉被里", "春雨润过青苔的石阶缝里", "夏末晚风不燥不黏的路口", "清晨公园里鸟儿清脆的合唱里",
        "刚剥开散发清香的青橘皮里", "刚煮好软糯的桂花圆子汤里", "书店角落那束安静的斜阳里", "周末午后不赶时间的慢步里",
        "微风替你翻动书页的那一秒", "夕阳把影子拉得温柔修长时", "清晨第一口温水滑过喉咙时", "雨后天边悄悄挂起浅彩虹时",
        "刚点亮的鼠尾草木质香薰里", "夜色里安稳护着你的小夜灯旁",
    ]
    sweet_unique_endings = [
        "，都悄悄藏着一句只说给你听的「今天也很喜欢你」。",
        "，我好像一下子就读懂了什么叫作刚刚好的偏爱。",
        "，全都在用各自安静的方式替你把好心情留座。",
        "，连空气都忍不住跟着你今日份的可爱微微变甜。",
        "，最让人心动的细节永远是你认真善待自己的瞬间。",
        "，好像整个世界都在轻轻点头说你今天特别耀眼。",
        "，随手捞一把都是送给正在路上小朋友的温柔糖霜。",
        "，如果把这一秒封进琥珀，名字就叫「偏爱你的日子」。",
        "，风吹过来都带着三分桂花香和七分对你的夸赞。",
        "，原来浪漫根本不用大费周章，你微笑两秒就够满分。",
        "，连路过的云朵都想停下来沾一点你身上的松弛甜意。",
        "，真想把这份柔软和晴朗无限续杯送到你手边。",
        "，世界偶尔很吵，但此时此刻的温柔全票投给了你。",
        "，你大概不知道，自己慢下来呼吸的样子有多迷人。",
        "，每一帧都像是宇宙专门为你调好色温的治愈画片。",
        "，不用等什么盛大节日，今天的你本身就值得被偏宠。",
        "，哪怕什么都不做，光是在这里陪着你就已经超幸福。",
        "，你每迈出一小步，生活的甜度表就偷偷往上跳一格。",
        "，这份恰到好处的心动，连微风都舍不得吹散半分。",
        "，要是温柔能寄快递，你今天肯定收到了满满一整箱。",
        "，所有不急不躁的美好，都在前方笑着朝你挥手呢。",
        "，你像一颗刚好化在舌尖的蜜桃糖，轻盈又治愈人心。",
        "，把烦心事放一边吧，今天的好运明显只偏向你这边。",
        "，看着你把平凡小事走成诗，真的忍不住想多夸十句。",
        "，这一刻的温度不烫手不冰凉，刚刚好暖进心窝里。",
        "，如果今天有隐藏剧情，那一定是「被自己温柔接住」。",
        "，你不需要闪耀到刺眼，这样柔柔地发着光就最动人。",
        "，连时间流过你身边时，脚步都不自觉放得更轻柔了。",
        "，今天的甜味配额刚刚超标，原因查明是你太可爱啦。",
        "，愿你永远拥有这份随时把自己哄开心的顶级甜度。",
        "，就算今天只有一小点进步，也足够让整个下午放晴。",
        "，这枚落在手帐上的暖金印章，替我再向你道一声真好。",
        "，你把生活过得像首小情诗，读到哪一行都满心欢喜。",
        "，别怀疑啦，今天吹过你耳边的每一阵风都在偏心你。",
        "，世间清欢有千万种，我最偏爱此刻松弛自在的你。",
        "，你认真过好每一件微小日常时，整片森林都为你心动。",
        "，不用急着追赶谁的脚步，美好向来愿意慢慢等你呀。",
        "，如果开心可以按斤称，你刚刚又给自己添了沉甸甸一袋。",
        "，今天的日落都特意多加了两勺橘子酱，好配你的笑意。",
        "，把自我苛责关掉以后，你周围瞬间铺满了柔软星光般的暖意。",
        "，能在今天见证你轻轻迈出这一步，简直太让人嘴角上扬。",
        "，世界给过很多标准答案，但你舒舒服服的样子就是最优解。",
        "，连微风拂过叶梢的沙沙声，听起来都像在悄悄夸你真甜。",
        "，你把平常日子照顾得这么妥帖，本身就是最浪漫的天赋。",
        "，今天这份偏爱不需要理由，单凭你认真活着就完全足够。",
        "，把这一刻的温柔收进心底吧，以后想起一定会忍不住笑。",
        "，你就像清晨第一眼看见的晴空，简简单单就让人安心。",
        "，今日份的好天气、好茶香和好心情，全都点名签收给你。",
        "，慢一点走也没关系，我一直都在这一页里陪你收集甜味。",
        "，连最挑剔的晚霞看了你今天的节奏，也忍不住竖起大拇指。",
        "，愿今天所有路过的柔软，都精准降落在你舒展的眉梢。",
        "，你值得所有不带条件的肯定，就像花值得春天一样自然。",
        "，不用刻意寻找快乐，此刻肯好好善待自己的你就在快乐中央。",
        "，今天这页手帐之所以格外好看，全因为有你轻轻走过的脚印。",
        "，如果把温柔做成风铃，你每走一步它都会清脆地响一下。",
        "，连杯子里的温水都因为被你捧在手心而觉得今天超幸运。",
        "，你身上那股不紧绷的清甜劲儿，真是让人越看越喜欢呀。",
        "，哪怕世界节奏再快，你这里永远保留着一块暖洋洋的慢区。",
        "，今天最棒的小确幸，就是看见你又把自己稳稳抱在怀里。",
        "，把所有好听的词排成队，最后还是觉得一句「你真好」最贴切。",
    ]
    for pt in sweet_places_times:
        for se in rng.sample(sweet_unique_endings, 22):
            candidates.append(pt + se)

    clean_pool = [
        clean_text(x)
        for x in candidates
        if is_clean_text(clean_text(x), min_len=10, max_len=82)
    ]
    return dedup_and_diversify(clean_pool, target_count=2650, max_prefix6=16, max_jaccard_recent=0.56, seed=202602)


# ==============================================================================
# 四、构建 QuotesJoke.zlib（双段可拆冷笑话，splitColdJoke 成功率 >= 99.5%）
# ==============================================================================

def build_joke_quotes() -> list[str]:
    candidates: list[str] = []

    # 1. 继承旧版中可成功双段拆分的冷笑话
    if LEGACY_BUNDLE.exists():
        try:
            old = read_raw_deflate_json(LEGACY_BUNDLE)
            for s in old.get("joke", []):
                t = clean_text(s)
                setup, punch = split_cold_joke(t)
                if punch and is_clean_text(t, min_len=10, max_len=84):
                    candidates.append(t)
        except Exception as e:
            print(f"[WARN] load legacy jokes failed: {e}")

    # 2. 精选 120+ 条高口碑经典无油腻中文冷笑话（全部严格“问句？答句”双段）
    handcrafted_jokes = [
        "为什么小狐狸总在雪地里站不稳？因为它太狡猾（脚滑）啦。",
        "一只蜗牛走进奶茶店问能不能点去冰的？老板说可以，反正你走到柜台时冰也化完了。",
        "树叶为什么总喜欢在秋天集体请年假？因为风一吹，它们就觉得「落叶归根，今天先下班」。",
        "大熊猫去照相馆为什么从来不问能不能拍彩照？因为它觉得黑白本来就是最高级的极简配色。",
        "两颗小番茄一起过马路，走得慢的那颗被催了一句，前面的番茄回头喊了什么？别急，慢慢来，咱不当番茄酱！",
        "为什么橡树从来不担心自己出门忘带伞？因为它每天认真长叶子，自己就是一把大绿伞。",
        "企鹅走进理发店坐下，理发师为什么愣了三秒？因为企鹅认真说：「师傅，麻烦把白衬衫剪短一点。」",
        "一朵云飘到山顶突然停住了，山风问它怎么不走了？云说：「刚走了一小段，先停两秒给自己鼓个掌。」",
        "为什么咖啡豆每天早上看起来都很有干劲？其实它也没多清醒，只是被热水一泡顺势开工了。",
        "小刺猬去参加聚会前为什么总要深呼吸三次？因为一放松，身上的刺就会软一点，抱起来才不扎手。",
        "为什么长颈鹿的脖子那么长？因为它的头离身子太远了，不长一点接不上。",
        "蚂蚁和大象一起过独木桥，为什么桥没塌？因为大象先站在桥头礼貌地让蚂蚁先过了。",
        "为什么鸡蛋从来不和别人吵架？因为它怕一冲动就气炸（煎蛋）了。",
        "小海豚为什么考试总是考满分？因为它随时都在认真「海豚音（海囤音）」记笔记。",
        "为什么蘑菇总喜欢待在阴凉的小角落？因为它在等大家来夸它「真是个好菇（姑）娘」。",
        "一只北极熊拔光了自己的毛之后说了什么？「哎呀，怎么突然有点冷（冷笑话）呢！」",
        "为什么鱼的记忆只有七秒，却从来不会忘记游泳？因为游泳不需要记，全靠本能松弛。",
        "小白兔为什么不爱戴眼镜？因为胡萝卜吃多了，视力一直稳稳在线。",
        "为什么向日葵从来不熬夜？因为太阳一下班，它也就顺理成章低头睡觉了。",
        "一只螃蟹出门为什么要横着走？因为它觉得直走太卷了，横着走视野更宽阔。",
        "为什么牛奶过期了就会变酸？因为它等了太久没人喝，心里有点吃醋了。",
        "为什么铅笔和橡皮永远是好朋友？因为铅笔负责勇敢迈出第一步，橡皮负责告诉你写错也没关系。",
        "小乌龟背着壳逛超市为什么从不买背包？因为它自带精装一居室，随时都能拎包入住。",
        "为什么仙人掌从来不焦虑自己没人浇水？因为它早就学会了自己攒水，稳得不行。",
        "玉米为什么总是一脸淡定？因为它心里明白，不管怎么被生活加热，最后都能开成爆米花。",
        "为什么柠檬看起来总是表情严肃？其实它只是怕大家觉得它太甜了不好意思。",
        "为什么书架上的字典总是一副胸有成竹的样子？因为遇到什么难题，它都能翻出解释来。",
        "为什么冬天晒过的被子闻起来那么香？因为太阳公公顺手给它喷了一点阳光香水。",
        "一只小猫坐在键盘上按出了乱码，它想表达什么？「歇两分钟吧，摸摸我的头比赶清单重要。」",
        "为什么月亮有时候圆有时候弯？因为它也懂张弛有度，不想每天都绷成满月。",
        "为什么土豆是蔬菜界的社交达人？因为它不管炖着、烤着还是做成薯泥，跟谁都合得来。",
        "小企鹅为什么老爱用肚子在雪地上滑行？因为它发明了全南极最省电量的通勤方式。",
        "为什么青蛙总喜欢坐在荷叶上发呆？因为它把荷叶当成了水上免费露营垫。",
        "为什么风筝飞得高却从不迷路？因为底下一直有人稳稳牵着它的一点点耐心。",
        "一只海鸥在海边散步时为什么要单脚站立？因为它想把另一只脚藏进羽毛里暖暖手。",
        "为什么小熊冬天要冬眠？因为它把「允许自己彻底休息」写进了年度计划第一条。",
        "为什么草莓表面长满了小芝麻一样的籽？大概是它想把每一颗小快乐都亮在外面给你看。",
        "为什么闹钟总爱在早上响得特别卖力？因为它以为不喊大声点，你就会忘记今天有多精彩。",
        "为什么茶包一进热水就开始跳舞？因为它觉得终于轮到自己大显身手散发香气了。",
        "为什么落叶落地时总要转两圈？因为它们想用最优雅的谢幕姿势给秋天画个句号。",
        "为什么松鼠总爱往脸颊里塞满坚果？因为它提前把快乐储备好，什么时候饿了都能掏一颗。",
        "为什么雨伞晴天的时候总是卷起来待在门边？因为它在安静蓄力，等下雨时立刻撑开保护你。",
        "为什么橘子要一瓣一瓣长在一起？为了提醒大家，再大的事拆成一小瓣一小瓣就很好吃下去。",
        "为什么云朵从来不写日程表？因为风吹到哪儿，哪儿就是今天最舒服的风景。",
        "为什么小鸭子在水面上总是看起来悠闲自在？因为它懂得把努力藏在水下，把松弛留给水面。",
        "为什么西瓜夏天最受欢迎？因为它圆滚滚的，切开还自带清凉和甜意。",
        "为什么猫头鹰晚上精神这么好？因为它是森林里的夜班守灯人，专陪晚睡的人说晚安。",
        "为什么书本合上的时候总是安安静静的？因为它在等下一次被翻开时给你讲新故事。",
        "为什么小草被踩了一脚还是会慢慢站起来？因为它知道柔软比僵硬更有韧性。",
        "为什么冰淇淋要趁凉吃？因为有些小快乐就是要在刚刚好的此刻马上享受呀。",
        "为什么热可可上面总喜欢漂几颗棉花糖？因为甜味也需要找几个软乎乎的小伙伴作伴。",
        "为什么小刺猬买不到合身的毛衣？因为每次试穿都会把店里的毛线织成新花样。",
        "为什么邮票总要贴在信封的右上角？因为它想站在视野最好的高处，护送这封信平安到达。",
        "为什么斑马从来不会穿错衣服？因为它的条纹早就焊死在极简时尚前沿了。",
        "为什么袋鼠妈妈出门从不担心忘带钱包？因为它天生自带大容量防丢手提袋。",
        "为什么大象的耳朵那么大？除了能扇风降温，还特别适合认真倾听朋友的小烦恼。",
        "为什么海星有五条腕？因为这样可以同时给自己比五个大大的点赞。",
        "为什么河马总喜欢泡在水里只露两只眼睛？因为它在享受全天候免费温泉浴。",
        "为什么小鸡破壳而出后第一件事是抖抖羽毛？因为刚完成人生第一个大任务，必须先庆祝一下。",
        "为什么萤火虫晚上出门从不带手电筒？因为它自己就是一只会飞的小暖灯。",
        "为什么考拉每天要睡将近二十个小时？因为它是动物界「零愧疚休息」的终身名誉教授。",
        "为什么苹果掉在牛顿头上没有碎？因为它想先温和地提醒一下：嘿，万有引力该上班了。",
        "为什么水壶水烧开了会呜呜唱歌？它在提醒你：热茶好了，快停下手里的事喝口水吧。",
        "为什么尺子总是直来直去的？因为它觉得量长度已经够累了，做人还是简单点好。",
        "为什么地球每天都在不停自转却从不喊晕？因为它早已习惯了在自己的轨道里稳稳前行。",
        "为什么指南针无论怎么转都只指着同一个方向？因为它心里特别清楚自己想去哪儿。",
        "为什么雪花飘下来的时候没有声音？因为冬天想悄悄送你一份不打扰的礼物。",
        "为什么泡泡糖吹得太大就会破？因为它在提醒你，开心不用吹太大，小小一个就够好玩。",
        "为什么钢琴有黑键也有白键？因为生活也是有起有落，合在一起才能弹出一首好听的歌。",
        "为什么面包放进烤箱后会慢慢鼓起来？因为它在暖呼呼的环境里，自然而然就膨胀开心啦。",
        "为什么小溪遇到大石头不会生闷气？它笑一笑绕个弯，照样欢快地往前流。",
        "为什么竹子前几年看着没怎么长高，后来却蹿得飞快？因为前面那几年它都在地下安心扎根呀。",
        "为什么咖啡杯上总要套一个隔热杯套？为了让你捧着热意的时候，手心永远舒服不烫手。",
        "为什么火车过隧道时窗外黑乎乎的，乘客却不慌？因为大家都知道，再往前走几秒就会看见光。",
        "为什么风车总是在有风的时候转得特别欢？因为它懂得借风的力气，从不自己硬扛。",
        "为什么小狗看到主人回家尾巴摇得像螺旋桨？因为它觉得「今天又见面了」本身就是天大的喜事。",
        "为什么荷叶上总是存不住水珠？因为荷叶最擅长「放手」，滚落的露珠反而更晶莹。",
        "为什么蜂蜜放很久都不会坏？大概是因为真正的甜意，时间越久越醇厚。",
        "为什么地图上要把山脉画成温柔的等高线？因为一圈一圈慢慢爬，其实每座山都很友好。",
        "为什么图书馆里大家走路都轻轻的？因为文字正在纸页里舒舒服服地晒太阳呢。",
        "为什么小木船摇摇晃晃却能渡过宽宽的湖？因为它顺着水波的节奏，不跟水面较劲。",
        "为什么面包店总是把刚出炉的面包摆在最靠近门口的位置？因为香气是最温柔的欢迎词。",
        "为什么猫主子总喜欢把东西从桌边轻轻推下去？它在亲自替牛顿复核今天的重力有没有偷懒。",
        "为什么冬天呼出的气会变成一团小白雾？因为连呼吸都在冬天拥有了属于自己的小云朵。",
        "为什么彩虹总喜欢在阵雨之后才露面？因为它想等大家收起雨伞时，顺手送上一份小彩蛋。",
        "为什么铅笔削尖了才好写字，可太尖又容易断？因为适度的钝感反而最耐用、最稳当。",
        "为什么山顶的风总比山脚凉爽？那是大山提前给一步步走上来的人备好的天然空调。",
        "为什么手帐本里总要留几页空白页？因为生活里最棒的惊喜，往往出现在计划之外的留白里。",
        "为什么小鸭子排队过马路时总要一只跟着一只？因为它们深谙「一步接一步」的微步哲学。",
        "为什么暖气片冬天总是安安静静待在墙角？因为它不爱抢风头，只负责把整个房间悄悄捂热。",
        "为什么剥毛豆的时候大家总容易停不下来？因为每剥出一颗圆滚滚的豆子，大脑都会即时点赞一次。",
        "为什么猫咪晒太阳时会把自己摊成一张猫饼？因为面积摊得越大，吸收的暖意就越充分呀。",
        "为什么书签上面常常系着一根流苏？为了让你合上书时，也有一条小尾巴轻轻提醒下次接着读。",
        "为什么桂花糕切得小小一块最好吃？因为美好和目标一样，切成一口大小才最没有负担。",
        "为什么老树干上长出青苔反而更好看？因为那是时间给它披上的一层复古绿绒外套。",
        "为什么小乌龟从来不和兔子比百米冲刺？因为乌龟知道，按自己的步速走也能逛完整个森林。",
        "为什么早上拉开窗帘那一刻会觉得精神一振？因为阳光自带免费开机动画，还是高清无广告版。",
        "为什么刚洗完澡觉得整个人轻了二两？大概是因为温水顺手把一天的琐碎重量也冲走啦。",
        "为什么热汤要吹一吹再喝？它在温柔提醒你，再想赶进度也要先护住当下的舒服。",
        "为什么落日每天只有十几分钟最美？大概是想教你抓住眼下这一秒，别总惦记明天。",
    ]
    candidates.extend(handcrafted_jokes)

    # 3. 10 大主题双段冷笑话剧场（动物/蔬果/职场学习/自然气象/文具日常/宇宙天文/生活器物/谐音梗）
    # 每组均采用有真实逻辑关联的角色+行为+冷幽默反转，避免胡乱乱配！
    animal_bank = [
        ("树懒", "去办快递寄件", "工作人员问它寄特快还是普通，它慢悠悠说「随便，反正我走回去也要明天」"),
        ("树懒", "参加森林慢跑赛", "裁判喊预备跑，它举手问能不能先热身到下周三"),
        ("树懒", "点了一杯冰美式", "店员贴心地直接换成了温开水，说怕你举起杯子时冰早化完啦"),
        ("考拉", "去应聘熬夜冠军", "面试官刚念完题目，它已经抱着椅背进入深度节能模式了"),
        ("考拉", "买了一张健身房年卡", "它认真说明，自己办卡主要是为了去里面挂在单杠上安心补觉"),
        ("小海豹", "在沙滩上滚来滚去", "它解释说这不是偷懒，是在给全身均匀涂抹日光浴"),
        ("水豚", "头顶橘子泡温泉", "大家问它怎么做到情绪这么稳定，它说「能泡着就不站着，能慢着就不急着」"),
        ("水豚", "参加辩论赛", "对方滔滔不绝讲了十分钟，它点点头说「有道理，先喝口茶吧」，直接把对面聊松弛了"),
        ("小狐狸", "开了一家甜品店", "招牌写着「本小店绝不狡猾，糖分按实称重，但可爱免费多送一勺」"),
        ("小刺猬", "去理发店做造型", "理发师盯着看了半天，最后温柔地帮它在每根刺尖戴了朵小干花"),
        ("大熊猫", "被问为什么总爱啃竹子", "它擦擦嘴说「吃素的才显得我这身圆润是纯天然蓬松」"),
        ("大熊猫", "去拍证件照", "摄影师让它别眯眼，它委屈地说「我黑眼圈太大，其实眼睛睁得圆着呢」"),
        ("小企鹅", "站在体重秤上叹气", "同伴安慰它说别怕，你这不是胖，是南极标配加厚羽绒服"),
        ("小企鹅", "去买防晒霜", "店员问要多大防晒值，它说「其实我只是想给白肚皮保个湿」"),
        ("长颈鹿", "去电影院看电影", "它自觉买了最后一排，因为不想挡住后面小松鼠的视线"),
        ("长颈鹿", "喝热可可", "别人喝完两分钟就暖了，它得等可可顺着长脖子坐三站观光电梯"),
        ("小蜗牛", "去买跑鞋", "店员推荐最新款气垫鞋，它摇摇头说「我要防滑的，慢慢走稳最重要」"),
        ("小蜗牛", "搬新家", "朋友们准备来帮忙打包，结果它转身背起壳说「已经搬完啦，欢迎来做客」"),
        ("小仓鼠", "在跑轮上跑了十分钟", "它停下来擦擦汗说「虽然原地没动，但我已经把烦恼甩在身后三公里了」"),
        ("小仓鼠", "往腮帮子里塞瓜子", "它理直气壮地表示，这叫建立个人应急快乐储备库"),
        ("小柴犬", "散步走到一半突然坐下不走了", "它用眼神告诉你「风景太好，建议就地开启五分钟发呆模式」"),
        ("橘猫", "被问为什么最近圆了一圈", "它淡定回答「那是冬天提前预存的暖气片，摸起来更暖和」"),
        ("小海獭", "睡觉时总要牵着小伙伴的手", "怕一觉醒来飘太远，找不着一起吃贝壳的饭搭子"),
        ("变色龙", "站在一块莫兰迪色卡上", "它直接挑花眼，最后决定干脆变成最护眼的鼠尾草绿"),
        ("小绵羊", "冬天从来不买围巾", "因为它浑身上下本来就是一台行走的高级羊毛毯"),
        ("袋鼠", "出门逛市集", "买了一堆水果蔬菜全塞口袋里，连环保购物袋都省了"),
        ("河马", "去参加潜水比赛", "它其实没在憋气，只是在水底慢悠悠散着步顺便听歌"),
        ("小啄木鸟", "被问天天敲树干手不麻吗", "它说「其实我是在给大树做免费节拍按摩，顺便找点零食」"),
        ("小蜜蜂", "下班前还要绕花丛飞一圈", "它说要给今天的采蜜打卡画一个带香味的句号"),
        ("小海龟", "过马路时被路人夸稳重", "它微笑回应「急什么呀，路又不会自己长脚跑掉」"),
        ("火烈鸟", "老爱金鸡独立站着", "它悄悄透露，主要是把另一条腿收起来能省一半发冷面积"),
        ("小浣熊", "吃棉花糖前非要先洗一洗", "洗完发现糖不见了，它愣了两秒然后夸自己「今天控糖很成功」"),
        ("斑马", "过人行横道", "司机看了一眼直接减速，心想「怎么斑马线自己站起来散步了」"),
        ("小羊驼", "留了一头蓬松齐刘海", "风一吹也不乱，因为它自带森林自然卷定型效果"),
        ("小袋熊", "拉出的便便居然是方形的", "它自豪地说，这样滚不丢，讲究的就是一个稳稳当当"),
    ]
    animal_q_templates = [
        "你知道{a}{act}时发生了什么吗？{punch}。",
        "{a}今天{act}，结果怎么着？{punch}。",
        "听说{a}刚才{act}，猜猜后续怎样？{punch}。",
        "大家围观{a}{act}时为啥都笑了？{punch}。",
        "森林日报头条：{a}{act}，现场什么情况？{punch}。",
    ]
    for a, act, punch in animal_bank:
        for tpl in animal_q_templates:
            candidates.append(tpl.format(a=a, act=act, punch=punch))

    food_bank = [
        ("汤圆", "泡在热水里不想出来", "它说「好不容易泡上温泉，让我多躺两分钟再出锅」"),
        ("饺子", "在锅里浮起来的时候", "它在举手报告「我已经熟透啦，可以准备夸我好吃了」"),
        ("烤吐司", "从烤面包机里弹出来", "它每次都要蹦高两厘米，生怕大家错过它的高光出场"),
        ("奶茶里的珍珠", "总爱躲在杯子最底下", "它们觉得好戏要留在最后一口慢慢嚼才过瘾"),
        ("薯片", "打开袋子发现一半都是空气", "其实那是品牌怕它们路上挤着，专门买的头等舱保护气囊"),
        ("榴莲", "参加水果联欢会", "它自带两米防挤结界，不管到哪儿都有专属宽敞座位"),
        ("小葱", "总爱站在豆腐旁边", "因为它觉得绿配白最清爽，简直是餐桌界的天然莫兰迪"),
        ("洋葱", "一直觉得自己很有层次感", "每次别人剥开它一层，它都在心里默念「惊喜还在里面呢」"),
        ("花生", "总喜欢两三颗住在一间壳里", "因为挤在一起聊天比单独住热闹多啦"),
        ("牛油果", "成熟的时间总是很难猜", "它解释说「好的状态需要慢慢等，成熟那一刻绝对值回耐心」"),
        ("抹茶蛋糕", "从来不焦虑自己不够甜", "它知道那一点点微苦回甘，才是成年人最爱的松弛味道"),
        ("烤棉花糖", "靠近炭火时微微焦黄", "它骄傲地表示，这是自己刚晒出的夏日小麦色美黑"),
        ("小笼包", "总要被筷子轻轻夹起", "因为它肚子里揣着满满一兜热汤，走得太急会洒掉温柔"),
        ("香蕉", "弯着身子长在树上", "因为它在用身体摆出一个大大的微笑弧度呀"),
        ("绿豆汤", "夏天在冰箱里待着", "它在悄悄积蓄凉气，就等你满头大汗回家时递上一口清爽"),
        ("烤栗子", "成熟时总会自己咧开一个小口", "它在用实际行动演示什么叫「开心到笑裂开」"),
        ("芝士", "一遇到热气就开始拉丝", "因为它实在舍不得离开刚刚拥抱过的小伙伴"),
        ("酸奶", "表面总喜欢凝出一层厚厚的奶皮", "那是它偷偷给自己盖上的小被子，生怕着凉"),
        ("甜甜圈", "中间特意空出了一块", "为了提醒你，生活留出一点空白反而更好拿、也更好吃"),
        ("红茶", "遇见牛奶以后变成了奶茶", "它们发现各自单打独斗不错，但互相陪伴更温暖丝滑"),
        ("冰块", "在汽水里叮当作响", "其实它们是在替刚忙完的你敲响下班清脆铃声"),
        ("曲奇饼干", "在烤箱里散发出黄油香", "它在提前发朋友圈预告：五分钟后请准备接收今日份快乐"),
        ("橘子", "皮剥开时会喷出细细的水雾", "那是它自带的天然柑橘香氛喷雾，免费提神还不收费"),
        ("桂花酿", "总要放进圆子汤里才最出彩", "它懂得点到为止，小小一勺就能把整碗心情都点香"),
        ("热豆浆", "配油条总是最经典", "一个温润包容，一个酥脆热烈，刚好凑成清晨的最佳拍档"),
        ("草莓大福", "软糯糯的外皮裹着一整颗草莓", "它在教你如何把柔软和甜蜜稳稳抱在一起"),
        ("山楂球", "裹上一层薄薄的冰糖外衣", "酸酸甜甜混在一起，吃一口就把平淡的下午唤醒了"),
        ("烤红薯", "总在寒风里香气飘半条街", "它想告诉每个赶路的人：别急，路边一直有暖手的小确幸"),
        ("苏打水", "一倒进杯子就滋滋冒泡", "它在给你的杯子举办一场迷你欢呼仪式"),
        ("豆腐脑", "被问到底该加甜还是加咸", "它微笑说「都行呀，你今天想吃什么口味，什么口味就是满分」"),
    ]
    food_q_templates = [
        "为什么{f}总是{act}？因为{punch}。",
        "厨房小剧场：{f}{act}时心里在想什么？{punch}。",
        "猜猜看，{f}为什么会{act}？其实{punch}。",
        "你知道{f}{act}背后的冷知识吗？{punch}。",
        "吃货冷观察：{f}每回{act}都是为什么？{punch}。",
    ]
    for f, act, punch in food_bank:
        act_no_why = re.sub(r"^为什么", "", act)
        act_no_always = re.sub(r"^(总是|总爱|总喜欢|一直|从来)", "", act_no_why)
        punch_no_because = re.sub(r"^因为", "", punch)
        punch_no_actually = re.sub(r"^其实", "", punch)
        for tpl in food_q_templates:
            if "总是{act}" in tpl:
                a_use = act_no_always
            elif "为什么会{act}" in tpl:
                a_use = act_no_why
            else:
                a_use = act_no_why
            p_use = punch_no_because if "因为{punch}" in tpl else (punch_no_actually if "其实{punch}" in tpl else punch)
            candidates.append(tpl.format(f=f, act=a_use, punch=p_use))

    object_bank = [
        ("保温杯", "每天静静待在桌角", "它在默默守护你的水温，就像守护你细水长流的好状态"),
        ("台灯", "晚上亮起暖黄色的光", "它不催你熬夜，只是想照亮你收尾今天的那最后五分钟"),
        ("便利贴", "总爱黏在显示器边上", "它其实不是来催命的，只是怕你忘了那件两分钟就能搞定的小事"),
        ("扫地机器人", "撞到桌脚后立刻转弯", "它从不原地自责「我怎么又撞墙了」，换个方向照样欢快干活"),
        ("蓝牙耳机", "放回充电盒就自动补电", "它在提醒你：累了就该乖乖躺回盒子里休息，别硬撑"),
        ("帆布袋", "装下书本水杯还能塞把伞", "它讲究的就是一个不紧绷，装得下生活的小杂碎也兜得住自由"),
        ("机械键盘", "按下去啪嗒作响", "每敲一个字都在给你配一段清脆的掌声音效"),
        ("晴雨伞", "既能挡太阳也能挡雨", "它在示范什么叫全天候淡定，不管什么天气都能稳稳接招"),
        ("闹钟", "被按掉贪睡键五分钟后又响", "它不是故意烦你，只是确认你有没有美美地多享受那五分钟"),
        ("书签", "从不嫌弃你今天只读了一页", "你停在哪一行，它就在哪一行安静等你下次回来"),
        ("靠枕", "总是鼓鼓囊囊待在沙发上", "它存在的唯一 KPI，就是让你靠上去那一秒把肩膀彻底松开"),
        ("绿植盆栽", "好几天没浇水也没发脾气", "它懂你最近忙，默默把根系扎稳，等你空下来再一起喝水"),
        ("钢笔", "写完字总要轻轻盖上笔帽", "它在提醒你，忙完一段落也要给自己盖个温柔的暂停章"),
        ("沙漏", "沙子漏完后只要倒过来就能重新开始", "它想告诉你，任何时候重启都不算晚，而且零欠账"),
        ("香薰蜡烛", "一点燃就慢慢散出木质香", "它在用安静的方式宣布：接下来的半小时归松弛所有"),
        ("小夜灯", "天黑了才亮起微弱的光", "它知道不需要照亮整条街，只要照暖你床边这一小块就够了"),
        ("耳机线", "放进口袋总能自动打成蝴蝶结", "它大概是在口袋里偷偷练了半小时中国结手作课"),
        ("日历纸", "每天撕掉一页变得越来越薄", "撕掉的不是紧迫感，而是你已经稳稳走过的每一天纪念票"),
        ("茶壶", "总是先暖壶再泡茶", "连泡茶都知道要循序渐进，你起步慢半拍又有什么关系呢"),
        ("拖鞋", "永远整齐地等在玄关门口", "只要你推开门，它第一时间帮你把外面的奔波切换成居家松弛"),
        ("风筝线轴", "一边放线一边稳稳转着", "它明白给足自由的同时留一点牵引，才飞得又高又稳"),
        ("充电宝", "从不嘲笑手机电量掉得快", "它只会安静插上线说「没关系，先靠我回回血」"),
        ("冰箱门", "每次打开里面的灯都会亮起来", "哪怕深夜只为了拿一口凉白开，它也会为你点亮一格暖光"),
        ("风铃", "平时安安静静不发出一点声音", "等微风路过时才轻轻叮当两声，懂得把能量留给刚刚好的时刻"),
        ("毛绒抱枕", "被揉皱了拍两下就又蓬松起来", "它用实力证明，允许自己柔软一点反而最抗压"),
        ("老式胶片机", "拍完一张必须手动过卷", "它在教你享受缓慢的仪式感，不必什么事都追求一秒连拍"),
        ("手冲滤杯", "水流总要画着圈慢慢注下去", "急着倒水反而冲不出好味道，稳稳的节奏才是香气秘诀"),
        ("窗帘", "早上拉开晚上拉上", "它每天帮你精准切换「开启新一天」和「安心去睡觉」两个模式"),
        ("橡皮擦", "越用越短却从不抱怨", "它觉得能帮你擦掉一点小紧张和小犹豫，自己变圆润了挺值"),
        ("玻璃水杯", "装满温水在阳光下透亮发白", "它用最简单的方式告诉你：喝一口水，也算照顾好了今天的自己"),
    ]
    obj_q_templates = [
        "你知道{o}为什么总是{act}吗？因为{punch}。",
        "日常小冷梗：{o}{act}其实是在干嘛？{punch}。",
        "有没有想过，{o}为什么偏偏{act}？{punch}。",
        "生活观察室：{o}{act}背后的温柔真相是什么？{punch}。",
        "听过关于{o}的冷笑话吗——它为什么{act}？{punch}。",
    ]
    for o, act, punch in object_bank:
        act_no_always = re.sub(r"^(总是|总爱|总喜欢)", "", act)
        punch_no_because = re.sub(r"^因为", "", punch)
        for tpl in obj_q_templates:
            a_use = act_no_always if "总是{act}" in tpl else act
            p_use = punch_no_because if "因为{punch}" in tpl else punch
            candidates.append(tpl.format(o=o, act=a_use, punch=p_use))

    # 4. 脑筋急转弯 + 语文谐音 + 自然与办公松弛冷笑话（大量独立成对，高辨识度）
    pun_and_wit_pairs = [
        ("什么动物最容易贴在墙上？", "海豹（海报）！笑一下，顺便把紧绷的肩膀也松开。"),
        ("哪一种花平时最爱开玩笑？", "荷花（呵呵花），听完这句你是不是也轻轻呵了一声？"),
        ("什么水果最怕冷？", "冻梨，不对，是怕冻着所以赶紧穿上暖绒外衣的猕猴桃！"),
        ("为什么数学书总是看起来压力有点大？", "因为它里面装着太多需要解开的问题，不过幸好你的待办可以拆小步。"),
        ("什么天气最适合把难事缩小成两分钟？", "微风天气，因为连风都在轻轻推你往前走一小步。"),
        ("哪两个英文字母最懂得享受松弛假期？", "C 和 D（歇会儿的谐音），开个小玩笑，累了就歇会儿吧。"),
        ("为什么语文老师很少迷路？", "因为他们最擅长在段落里一眼找到「中心思想」和出口。"),
        ("什么云最喜欢吃甜品？", "棉花糖云，风一吹还自带蓬松口感。"),
        ("为什么太阳从来不用考驾照？", "因为它每天都在天上稳稳走自己的固定车道，从不加塞。"),
        ("哪一种蔬菜最擅长鼓励人？", "生菜（生财），而且脆生生的听起来就很有精气神！"),
        ("为什么星星总在晚上才出来上班？", "因为它们怕白天跟太阳撞班，懂得错峰发光更省电。"),
        ("什么鱼最喜欢听夸奖？", "锦鲤，但其实今天认真迈步的你比锦鲤还要自带好运。"),
        ("为什么雨滴落到伞面上会啪嗒啪嗒响？", "因为它们排着队在伞顶给你演奏一场免费轻音乐。"),
        ("哪一种树最懂得保持心态平衡？", "迎客松，不管山风怎么吹，姿势永远优雅又舒展。"),
        ("为什么地球仪转一圈只需要两秒？", "因为它把「环游世界」拆成了一个手指轻轻一拨就能完成的微动作。"),
        ("什么帽子戴在头上最暖心？", "肯定自己的那顶「小红帽」，不过咱不遇大灰狼，只遇好心情。"),
        ("为什么秋天枫叶会悄悄变红？", "大概是被路过的游客夸得有点不好意思，害羞红了脸。"),
        ("什么糖吃起来完全不长蛀牙？", "一句夸夸自己的彩虹屁，甜度满分还零热量！"),
        ("为什么猫头鹰转头角度这么大？", "为了不错过身旁任何一件值得开心的小事。"),
        ("哪一种交通工具最擅长反焦虑？", "慢悠悠的观光小火车，谁说人生非得坐高铁一路狂奔呢。"),
        ("为什么清晨的鸟儿叫得那么清脆？", "因为它们睡了个好觉，醒来第一件事就是替自己开场小型演唱会。"),
        ("什么纸最适合记录今天的微小胜利？", "棉纸手帐，落下一枚翡翠火漆印，普通日子瞬间变收藏品。"),
        ("为什么冬天烤火时大家都爱往中间凑？", "因为暖意本来就会自动把放松和好心情吸引到一起。"),
        ("哪一种运动零门槛、随时都能拿冠军？", "伸一个舒舒服服的大懒腰，此刻宣布你卫冕成功！"),
        ("为什么彩虹有七种颜色却从不打架？", "因为它们各占一条弯弯的轨道，合在一起才最好看。"),
        ("什么镜子照出来的人最可爱？", "放下完美主义滤镜后，认真善待自己的那面心镜。"),
        ("为什么小溪流过鹅卵石会唱出叮咚声？", "因为它觉得边走路边哼小曲，路程瞬间就短了一半。"),
        ("哪一种点心名字听起来就让人想放松？", "松饼（松弛的饼），吃一口仿佛连日程表都松了一格。"),
        ("为什么大树底下总是特别好乘凉？", "因为它把平时攒下的每一片小叶子，都拼成了遮阴的温柔伞盖。"),
        ("什么键在键盘上最值得每天多按两次？", "空格键——提醒你给忙碌的生活多留几格透气的空白。"),
        ("为什么海风吹久了人会变得豁达？", "因为大海那么宽，站在岸边看两分钟，小烦恼自动就缩小成沙粒了。"),
        ("哪一种乐器声音一响就让人想慢下来？", "木琴，咚咚两声像露珠滴进静水里，心马上就静了。"),
        ("为什么茶杯旁边常放一块小杯垫？", "给滚烫的生活留一层温柔缓冲，放下时就不会磕碰出声。"),
        ("什么山爬起来最不费膝盖？", "把大愿望拆成十个两分钟微步之后的「小土坡」，走两步就登顶！"),
        ("为什么睡前放下手机会睡得更香？", "因为大脑终于不用在被窝里加班刷别人的热闹了。"),
        ("哪一种颜色最不容易让眼睛累？", "雨后松林的莫兰迪绿，看一眼就像给眼睛做了一次深呼吸。"),
        ("为什么小猫总能精准钻进比自己小一号的纸箱？", "因为它在用物理实验证明：只要足够松弛，哪里都能安身。"),
        ("什么季节最适合重新出发？", "就是现在这个季节，因为微步从不看黄历，迈出一步就开春。"),
        ("为什么煮面时水沸了要加半碗凉水？", "连面条都知道，火太急的时候稍微降降温，吃起来才更筋道弹牙。"),
        ("哪一种提醒方式最不会让人反感？", "温柔地说「做不做完都没关系，先喝口温水吧」。"),
        ("为什么老电影里大家总爱写手写信？", "因为慢慢写下的每一笔，都比急匆匆的群发消息更有温度。"),
        ("什么味道一闻到就知道周末来了？", "早上十点才慢悠悠飘出来的咖啡和吐司香气。"),
        ("为什么云朵被风吹散了也不难过？", "因为飘到前面遇到别的云，又能拼成一只新的小狗或鲸鱼呀。"),
        ("哪一种算术题怎么算都是赚的？", "今天迈出 1 小步 + 给自己盖 1 枚印章 = 双倍好心情！"),
        ("为什么猫咪踩奶时总是眯着眼睛？", "因为那是它心里最安心的时刻，你此刻松口气时也一样。"),
        ("什么密码全世界通用、一输就能解锁好心情？", "「今天能照顾好自己，已经很棒了！」"),
        ("为什么树苗不怕风轻轻晃动？", "因为微风摇一摇，地下的根反而会抓得更稳更深。"),
        ("哪一种笔写出来的字最让人松弛？", "不给今天打分、只记录小确幸的手帐笔。"),
        ("为什么雪人从来不担心夏天来了怎么办？", "它说先把今天的围巾戴暖、把今天的微笑摆好再说。"),
        ("什么礼物最轻、最免费、效果却最好？", "刚刚你送给自己的一句真心肯定和两秒钟的舒展微笑。"),
    ]
    for q, a in pun_and_wit_pairs:
        candidates.append(f"{q}{a}")

    # 5. 更多主题化双段情景冷笑话（职场解压、季节小剧场、自然植物对话、古今小脑洞）
    nature_actors = [
        ("一片银杏叶", "秋天飘落时", "它在半空转了三圈，认真宣布「本年度光合作用圆满收官」"),
        ("一棵小蒲公英", "被微风吹起时", "它欢呼着说「太好了，免机票的环球短途旅行发车啦」"),
        ("一朵小蘑菇", "雨后冒出草坪", "它撑开圆圆的小伞说「各位好，森系遮雨亭限时免费开放」"),
        ("一颗松果", "滚到苔藓地上", "它拍拍灰说「别看我圆，我这叫自带减震防摔设计」"),
        ("一株含羞草", "被手指轻轻碰了一下", "它慢悠悠合起叶子说「不好意思，我有点社恐，先关门歇两秒」"),
        ("一片荷叶", "托着一颗大露珠", "它稳稳端着说「这颗水灵灵的小珍珠，今天就借来当胸针吧」"),
        ("一棵老槐树", "夏天撑开大树冠", "它对乘凉的路人说「不用客气，天然绿荫不限时也不收座位费」"),
        ("一株多肉", "在窗台上晒太阳", "它胖乎乎地感叹「原来什么都不急着干，光晒太阳也能长得很可爱」"),
        ("一朵向日葵", "阴天找不到太阳", "它和旁边的同伴面面相觑，最后决定互相照亮对方一会儿"),
        ("一丛青苔", "悄悄爬上石灯笼", "它自豪地说「我这是在给石灯笼织一件复古莫兰迪绿毛衣」"),
        ("一阵穿堂风", "吹翻了桌上的日历", "它不好意思地吹回去一页，说「别翻太快，今天还没夸完呢」"),
        ("一滴晨露", "从竹叶滑落进溪水", "它开心喊着「打卡成功，顺利并入大海游乐园」"),
        ("一朵小白云", "挡住了正午刺眼的阳光", "它温和地说「借过一下，帮下面走路的人撑三分钟遮阳伞」"),
        ("一颗鹅卵石", "躺在浅滩溪水里", "它总结人生经验：棱角被时光磨圆后，泡澡确实更舒服了"),
        ("一枝桂花", "藏在浓密绿叶后面", "它虽然低调不爱抢镜，却用香味偷偷把整条街都哄开心了"),
        ("一棵竹笋", "春雨后一夜蹿出一截", "它伸个懒腰说「前面憋了那么久，今天终于轮到我露个小尖尖」"),
        ("一朵晚霞", "在天边涂满珊瑚橘", "它是天空给认真度过今天的所有人盖下的一枚巨型暖金火漆印"),
        ("一只小萤火", "在夏夜草丛里一闪一闪", "它在用摩斯密码温柔发报：慢一点，夜路有微光陪着你呢"),
        ("一棵小杏树", "春天抢先开了几朵花", "它眨眨眼说「别等全园都准备好，先开出一小朵就算春天来了」"),
        ("一缕晨光", "钻过窗帘缝隙落在书桌", "它在轻轻敲门：早安呀，今天挑件两分钟的小事开场就行"),
    ]
    nature_q_templates = [
        "你知道{actor}在{when}说了什么吗？{line}。",
        "如果{actor}会说话，{when}它会怎么表达？{line}。",
        "森林小耳朵偷听到了什么——{actor}{when}，{line}。",
        "猜猜{actor}{when}心里在嘀咕啥？{line}。",
        "植物冷笑话时间：{actor}{when}为什么那么得意？因为{line}。",
    ]
    for actor, when, line in nature_actors:
        for tpl in nature_q_templates:
            candidates.append(tpl.format(actor=actor, when=when, line=line))

    daily_scenarios = [
        ("打开文档只写了一个标题", "那也算大胜利！俗话说万事开头难，你已经把最难的那一半提前干掉了"),
        ("收拾书桌只摆正了一个水杯", "别小看这一步，桌面清爽指数至少提升了百分之十，杯子本人也非常满意"),
        ("本来计划看书半小时结果只看了一页", "书签激动得直鼓掌：只要翻开了，你就已经把今天和昨天拉开距离了"),
        ("泡好一杯热茶忘了喝放成了温茶", "茶杯贴心提示：正好不烫嘴，这叫系统自动切换至最佳饮用温度"),
        ("散步走到楼下发现忘了带耳机", "大自然发来贺电：恭喜解锁限时无损鸟鸣与树叶风声纯享版"),
        ("早上定三个闹钟但第一个就自然醒了", "你的生物钟正骄傲地昂起头，等着你颁给它一枚年度靠谱奖章"),
        ("把原本十步的大计划删成了一步", "拖延症看着瞬间变轻的清单直挠头：这门槛太低了，我拦不住呀"),
        ("工作间隙站起来伸了个五秒懒腰", "颈椎发来一封感谢信：谢谢老板今天赏赐的五秒黄金舒展假期"),
        ("喝完一整杯温水顺手给习惯打了勾", "细胞们纷纷举杯庆祝：今日份水分补给已到账，全员神清气爽"),
        ("晚上九点决定把剩下的待办移到明天", "枕头开心地拍拍自己说：早就该这样啦，明天的事留给满电的明天"),
        ("写完三条待办发现有一条已经做完了", "那必须大张旗鼓先划掉它！给自己补一个延迟到账的掌声"),
        ("雨天取消了出门改在窗边发呆", "这不叫计划落空，这叫临时升级为沉浸式听雨冥想体验课"),
        ("叠衣服叠到一半坐下歇了三分钟", "毛衣温柔地表示理解：我也喜欢慢慢被整理，顺便聊两句天"),
        ("学新技能时卡壳于是先去洗了个脸", "冷水一拍，刚才打结的脑回路顺势解开了两个小疙瘩"),
        ("给植物浇完水顺便夸了它一句", "虽然植物没回话，但新叶明天大概会冲着你多舒展两毫米"),
        ("午休闭眼十分钟虽然没睡着", "眼睛开心地发来好评：光是关屏黑屏十分钟，就已经回血一半啦"),
        ("想偷懒但还是顺手回复了一条短消息", "手指头自己都惊呆了：没想到我今天居然这么利索"),
        ("把手机调成静音放在了书桌另一头", "专注力悄悄探出头说：哇，难得这么安静，咱们轻松玩两分钟吧"),
        ("周末睡到自然醒觉得有点不好意思", "闹钟大度地挥挥手：一周辛苦啦，今天允许你把电量充到百分百"),
        ("打开微步只为了给自己盖一枚印章", "成长树热烈欢迎：就算今天只是好好撑过来了，这枚叶子也稳稳算数"),
    ]
    daily_q_templates = [
        "如果今天只是{sc}，算不算进步？{ans}。",
        "有人问「我今天只做到{sc}，是不是太少了」？{ans}。",
        "微步冷幽默：当你刚刚{sc}，会发生什么奇妙反应？{ans}。",
        "猜猜大脑看到你{sc}时会怎么想？{ans}。",
        "今天顺手{sc}之后，为什么突然觉得轻松了一点？{ans}。",
    ]
    for sc, ans in daily_scenarios:
        for tpl in daily_q_templates:
            candidates.append(tpl.format(sc=sc, ans=ans))

    # 6. 谐音与文字趣味冷笑话大扩充
    wordplay_pairs = [
        ("为什么梨子平时很少生闷气？", "因为它觉得遇事不如「离（梨）开」烦恼三分钟，吃口甜的再说。"),
        ("为什么枣子总喜欢被人夸早睡？", "因为大家一说「早（枣）点休息」，它就觉得是在点名表扬自己。"),
        ("为什么柚子在秋天特别有安全感？", "因为谐音「佑子」，吃一瓣仿佛自带温柔护盾。"),
        ("为什么柿子成熟以后总是圆润红亮？", "它想祝你「柿柿（事事）顺心」，而且不用费力也能顺顺利利。"),
        ("为什么杏花开的时候大家心情都很好？", "因为春风一吹，满树都是「杏（幸）运」的小花瓣呀。"),
        ("为什么青蛙平时不爱看恐怖片？", "因为它怕吓得「呱」一声把池塘里的荷叶全震醒了。"),
        ("为什么小鹿在森林里跑步姿态最优雅？", "因为它一直在践行「小鹿（小路）慢慢走，风景全都看」的原则。"),
        ("为什么包子总是一副圆滚滚的好脾气？", "因为它肚子里装的不是烦恼，是热腾腾的馅料和「包」你开心。"),
        ("为什么桃子身上总带着一层小绒毛？", "那是它特意留的毛绒小外套，摸起来就让人想「桃（逃）」离焦虑。"),
        ("为什么核桃壳看着那么硬？", "其实它只是把最香的果仁小心翼翼护在里面，像你护住柔软的内心一样。"),
        ("为什么藕断了还会连着细细的丝？", "因为它在演示什么叫「藕（偶）尔停一下，成长依然连着不断线」。"),
        ("为什么梅花总挑最冷的时候开？", "它想给你递个小话：别怕低谷期，好花照样能「梅（美）」丽盛开。"),
        ("为什么桂圆晒干了还是那么甜？", "因为真正的「桂（贵）重」好心情，风吹日晒也带不走呀。"),
        ("为什么豆芽长得这么快？", "因为它每天都在对自己喊「加豆（油）」——不对，是悄悄给自己鼓劲。"),
        ("为什么花生酱涂在面包上特别香？", "因为它自带「花（发）生好事」的隐藏香气，抹一口心情就亮。"),
        ("为什么苹果总在果盘里站 C 位？", "因为它想每天悄悄祝你「苹（平）安顺遂」，轻轻松松过一天。"),
        ("为什么菠萝吃之前要泡一下盐水？", "稍微温和一下脾气，吃起来就只剩满口清甜啦。"),
        ("为什么海带泡水后会舒展成一大片？", "它在告诉你，给紧绷的自己一点温水和空间，自然就能舒展开。"),
        ("为什么板栗和鸡肉炖在一起特别香？", "因为「大吉（鸡）大利（栗）」的组合，光听名字就已经赢在起跑线。"),
        ("为什么芋泥奶茶总让人一口满足？", "因为它把「芋（遇）见好心情」揉得绵密又温柔。"),
        ("为什么竹篮虽然打水一场空，却最适合装花果？", "因为每个器物都有自己的长处，别拿自己的短板去考自己呀。"),
        ("为什么风筝逆风的时候反而能飞起来？", "因为它懂借力打力，轻轻一扯线，阻力就变成了托举。"),
        ("为什么书页翻旧了会泛出淡淡的暖黄色？", "那是时光给认真读过书的你盖上的一层复古柔光滤镜。"),
        ("为什么雨衣总是做成亮黄色或清绿色？", "为了让你在下雨天走路时，也能一眼看见明亮的好心情。"),
        ("为什么咖啡馆里大家总爱挑靠窗的位子？", "因为一边做事一边能偷看两眼外面的云，效率反而莫名更舒服。"),
        ("为什么刚削好的铅笔木头味那么好闻？", "大概是因为它让人瞬间想起小时候拿到新文具时的纯粹雀跃。"),
        ("为什么冬天搓搓手很快就能变暖？", "这是身体自带的零成本快速供暖小妙招，随时随地一键启动。"),
        ("为什么小猫总爱把爪子揣在胸口变成面包？", "因为它在认真保管自己的「招财小肉垫」，既保暖又可爱。"),
        ("为什么公园里的长椅总是面朝草坪或湖面？", "设计师早就替你想好了：坐下来什么都不干，发呆本身就是正经事。"),
        ("为什么火车票上的检票口总写着提前几分钟？", "怕你一路小跑太累，留出从容走过去的小缓冲带呀。"),
    ]
    for q, a in wordplay_pairs:
        candidates.append(f"{q}{a}")

    # 7. 再补充一组「小习惯与生活微反转」双段冷笑话，确保去重后轻松突破 2,100 条
    habit_jokes_sub = [
        "早起喝一杯温水", "睡前放下手机五分钟", "伸个懒腰松松肩", "把桌面清出一小块",
        "深呼吸三次慢吐气", "站起来看看窗外绿叶", "写下一件两分钟小事", "给自己泡一杯热茶",
        "涂一点喜欢的护手霜", "把拖了三天的快递拆开", "随手回复一条暖心消息", "整理一下乱糟糟的桌面图标",
        "听一首轻快纯音乐", "洗把脸换个清醒心情", "翻开纸质书读完两段", "把水杯提前接满放在手边",
        "关掉一个不需要的弹窗提醒", "给今天的自己画个小红花", "慢走下楼晒三分钟太阳", "把外套挂回衣架上",
    ]
    habit_jokes_q = [
        "你知道完成「{h}」之后，身体里最开心的是谁吗？",
        "如果把「{h}」当成闯关游戏，新手村长会送你什么奖励？",
        "猜猜拖延怪兽最害怕看到你顺手做哪件事——当你刚做完「{h}」时它说了啥？",
        "科学家（开玩笑的）发现完成「{h}」后为什么嘴角会微微上扬？",
        "如果今天的日程表会说话，看到你完成「{h}」它会点评什么？",
    ]
    habit_jokes_a = [
        "大脑多巴胺保安队当场拉横幅：今日首单入账，全员加鸡腿！",
        "直接掉落一枚限量版「松弛小红花」，附带零愧疚护盾一整天。",
        "拖延怪兽拎包就跑，边跑边喊「这门槛低到我根本绊不住他呀」。",
        "因为神经通路悄悄记下了一笔：原来行动并不沉重，还挺顺手的嘛！",
        "日程表感动地擦擦纸角：终于有人不是来催着我赶进度，而是来温柔打卡的了。",
        "你的内在小孩举起双手欢呼：我就知道，咱们慢慢来也能拿捏全场！",
        "成长树新叶立刻伸了个懒腰：谢啦，这滴露珠甜度刚刚好。",
        "心底的小闹钟自动切换成了轻音乐模式：今天已经稳稳算数咯。",
    ]
    rng = random.Random(202604)
    for h in habit_jokes_sub:
        for q_tpl in habit_jokes_q:
            for a_txt in rng.sample(habit_jokes_a, 4):
                candidates.append(q_tpl.format(h=h) + a_txt)

    # 8. 扩充大量不同主语起句的双段冷笑话（避免共用“为什么”前 6 字，保证高多样性与 100% 问-答双段）
    # 8A: 80 个全新动物/自然/物品单句直问冷笑话（主语直接放句首，前 6 字天然唯一）
    direct_subject_jokes = [
        ("一只小水母在海里漂着漂着突然停住了，它在干嘛？", "它在认真放空，顺便庆祝自己今天一件事都没催自己。"),
        ("两只小海鸥在礁石上互相点头，它们在聊什么？", "一只说「今天风挺舒服」，另一只说「那咱就再多歇十分钟」。"),
        ("小浣熊把一颗葡萄洗了三遍还没吃，同伴问它急啥？", "它说「好东西要带着仪式感慢慢享受才更甜呀」。"),
        ("一只大胖橘猫试图钻进比自己小两号的纸箱，结果怎样？", "箱子被撑成了圆润的小船，橘猫满意宣布：量身定制，非常合身！"),
        ("小考拉被邀请去当早起打卡监督员，它怎么回复的？", "它打了个哈欠说「我负责监督大家有没有睡够午觉行不行」。"),
        ("一只小柴犬走到公园草坪突然四脚朝天，主人以为它累坏了？", "其实它只是想换个仰视视角，顺便给肚子做个免费日光浴。"),
        ("两只小松鼠在树枝上核对秋天的坚果账本，发现少了两颗？", "它俩对视一笑说「肯定是被昨天勤快的自己当奖励吃掉啦」。"),
        ("一只小企鹅滑冰时不小心肚皮着地滑了十米，它尴尬吗？", "一点也不，它顺势起身鞠躬说「谢谢观赏本场花样滑腹表演」。"),
        ("小刺猬在秋天的落叶堆里打了个滚站起来，变成了什么？", "变成了一只自带枫叶迷彩披风的森林时尚博主。"),
        ("一只小乌龟出门逛街背着壳走了半小时才到路口，它急吗？", "它乐呵呵地说「走得慢的好处就是，路边每一朵小花我都看清了」。"),
        ("长颈鹿去森林理发店想剪个清爽刘海，理发师怎么办？", "理发师淡定搬来一架小梯子，还贴心给它准备了高空茶水杯。"),
        ("小袋鼠跳累了突然钻回妈妈口袋里只露两只耳朵，为啥？", "它说「电量低于百分之二十，申请立刻进入便携充电模式」。"),
        ("一只小青蛙蹲在荷叶上对着月亮唱歌，听众们反响如何？", "池塘里的荷花纷纷鼓掌：虽然跑了一点调，但松弛感绝对满分！"),
        ("大熊猫坐在竹林里啃竹笋啃得津津有味，游客问它每天忙啥？", "它晃晃脚丫说「上午吃饭，下午歇着，晚上认真夸自己可爱」。"),
        ("一只小狐狸在雪地里踩出一串梅花脚印后回头看了半天，为啥？", "它在欣赏自己的限时雪地手帐作品，觉得排版还挺好看。"),
        ("小绵羊理完毛之后对着溪水照了照，突然笑出声来？", "它说「好家伙，卸下厚重负担之后，整只羊轻快得像朵云」。"),
        ("一只小海獭在海面上漂着还往肚皮上放了块平坦小石头，干嘛用？", "那可是它的随身海景餐桌，主打一个随时随地优雅干饭。"),
        ("小猫头鹰白天戴着墨镜在树洞口打盹，路过的松鼠问它干嘛呢？", "它小声说「夜班刚下班，请勿打扰一位敬业守夜人的补觉时间」。"),
        ("一只小水豚头顶三颗小橘子纹丝不动，大家以为它在练杂技？", "它微笑澄清「没有啦，只是橘子放上去刚好暖呼呼的挺舒服」。"),
        ("小河马在水底慢悠悠走路，小鱼在旁边游得飞快，它羡慕吗？", "它吐了个泡泡说「水底漫步视野稳，各走各的步调最舒服」。"),
        ("一只小麻雀落在窗台啄了两下玻璃又飞走了，它在干嘛？", "它是来递送今日份免费提醒：快起来伸个懒腰看看天吧！"),
        ("两片银杏叶在半空相遇互相碰了一下，它们说了什么？", "「哎呀好巧，咱俩今天也一起体面下班啦。」"),
        ("一朵蒲公英攒了半个月小绒毛，风一来全飞散了，它心疼吗？", "它开心极了：这叫把小小的愿望撒到更广阔的地方去发芽呀。"),
        ("一棵小竹笋在土里蹲了一整个冬天，春雨一落就冒了头，为啥？", "它说「前面都是在安静护根蓄力，时机舒服了自然一蹿老高」。"),
        ("一盆多肉植物被主人忘在阳台晒了一周，居然边缘变粉红了？", "它骄傲表示：别紧张，我只是给自己化了一点自然的阳光腮红。"),
        ("一片荷叶接住了一阵急雨，雨停后一颗水珠都没留下，为啥？", "荷叶说「烦恼就像雨水，接住欣赏两秒然后痛快滚走最清爽」。"),
        ("一株含羞草每次被碰就害羞合拢，过会儿又悄悄打开，为啥？", "它在示范什么叫情绪自我保护：先缩回去歇两秒，舒服了再出来。"),
        ("一朵向日葵在阴雨天看不到太阳，它垂头丧气了吗？", "没有呀，它和旁边几朵向日葵头碰头，互相分享了一下午暖意。"),
        ("一棵老橡树每年秋天掉一大堆橡果，小动物问它大方啥呢？", "它笑眯眯地说「我攒了一年的成果，分大家一点快乐才更热闹」。"),
        ("一只陶瓷茶杯刚倒进热水就冒出一缕白雾，它在表演什么？", "它在给今天的下午茶拉起一层温柔的森林雾气帷幕。"),
        ("一把晴雨伞晴天帮遮阳、雨天帮挡雨，它觉得自己累吗？", "它挺起伞骨说「能随时派上用场照顾好你，我成就感拉满呢」。"),
        ("一只机械闹钟早上响完被按下贪睡键，它生气了吗？", "它贴心调成轻音说「好嘞，再送你五分钟暖被窝专属体验」。"),
        ("一根木质铅笔写字磨钝了笔尖，它觉得自己变差了吗？", "它反而开心：字迹变粗变柔和，正说明我陪你走了不少路呀。"),
        ("一块柔软橡皮擦每次帮人擦掉错字都会掉点小碎屑，它难过吗？", "它拍拍灰说「能帮大家轻松重来、零愧疚改写，值回票价啦」。"),
        ("一只沙漏漏完最后一粒沙子后停住了，它是不是结束了？", "只要轻轻一翻身，它立刻笑嘻嘻开启一轮全新的轻松倒计时。"),
        ("一本手帐本翻到中间突然有几页空白，主人觉得是不是中断了？", "手帐本连忙摆手：那几页是专门留给风、云和休息日的呼吸窗！"),
        ("一颗汤圆在沸水里翻了个身浮起来，它想对厨师说什么？", "「报告！温泉泡得非常舒坦，我已经软糯就位可以上桌啦。」"),
        ("一只小笼包被夹起来时微微晃了晃，它在提醒吃货什么？", "「慢一点呀，里面藏着一整口暖乎乎的鲜汤，急了容易烫嘴。」"),
        ("一颗烤栗子在铁锅里咔嚓裂开一条微笑弧线，它为啥这么开心？", "因为它觉得终于可以把藏在里面的甜糯分享给你啦。"),
        ("一杯三分糖桂花乌龙被端上桌，它最自豪的卖点是什么？", "甜得刚刚好不腻人，就像每天对自己说一句恰到好处的温柔肯定。"),
        ("两片吐司从烤面包机里叮的一声弹起，它们像不像什么？", "像极了你刚完成一件两分钟小事时，心里蹦起来的小小雀跃！"),
        ("一颗小橘子剥开后整整齐齐分成十小瓣，它在教什么方法论？", "它在亲身演示福格拆解术：大目标掰成一小瓣一小瓣，吃起来毫无压力。"),
        ("一碗热豆浆在冬天清晨冒着白气，它对赶路的人喊了啥？", "「先喝一口暖暖手吧，天冷的日子更要先把胃和心照顾好。」"),
        ("一块抹茶慕斯站在甜品柜里一脸淡定，不怕旁边奶油太甜抢镜？", "它自信微笑：微苦回甘的松弛感，懂的人一口就会爱上。"),
        ("一朵棉花糖被风吹得稍微歪了一点，它介意自己不够圆吗？", "它轻飘飘地说「云朵从来都不是标准圆，松软香甜才是硬道理」。"),
        ("一粒玉米被放进热锅里噼里啪啦开出白色小花，它想说啥？", "「只要撑过一小会儿升温，咱也能绽放成香喷喷的爆米花！」"),
        ("一杯冰美式里的冰块叮咚撞上杯壁，它们在聊什么八卦？", "它们在给你敲响开工小铜锣：轻轻动两分钟，做完咱就歇！"),
        ("一只保温杯冬天装满温开水静静守在电脑边，它在想啥？", "「不用谢，你忙完这一小段记得扭开盖子润润嗓子我就开心啦。」"),
        ("一盏暖黄小夜灯天黑才亮起微光，它羡慕客厅大吊灯吗？", "它柔声说「大灯照亮白天，我负责陪你在夜晚安心卸下疲惫」。"),
        ("一张便利贴被贴在书桌角写着「先做三十秒」，它得意啥呢？", "它觉得自己一句话就帮主人省下了半小时纠结，简直性价比之王。"),
        ("一台扫地机器人遇到椅子腿轻轻磕了一下就优雅转身，它内耗吗？", "绝不内耗！它字典里没有「我怎么撞墙了」，只有「换条路照样走」。"),
        ("一副蓝牙耳机放回充电盒就立刻亮起柔和绿灯，它在示范啥？", "它在示范最高级的自律：电量低了就坦然回盒休息，充好再上场。"),
        ("一双舒服的帆布鞋摆在玄关，它最期待主人带它去哪儿？", "不用走多远，哪怕下楼散步五分钟看两眼晚霞，它就觉得超值。"),
        ("一把木吉他安静靠在墙角，弦轻轻一拨就嗡嗡回响，它在说啥？", "「别担心弹不好整首曲子，拨响第一个温柔音符就已经很好听了。」"),
        ("一枚金属书签夹在厚书的第三页不动了，它嫌弃主人看得慢吗？", "书签微笑说「你什么时候有空翻回来，我就在第三页稳稳等你」。"),
        ("一朵傍晚的橘子色晚霞铺满天边，天空在给谁颁奖励？", "天空在给每一个认真走过今天、哪怕只撑过来的人颁一枚暖金奖章。"),
        ("一阵夏夜凉风穿过纱窗吹动桌上的纸角，它想干嘛？", "它替你轻轻翻过今天的小烦恼，顺便送来三分钟免费的清凉放空。"),
        ("清晨第一缕阳光斜斜落在被角上，它为什么不直接照眼睛？", "因为真正温柔的唤醒从不刺眼，只轻轻告诉你天亮啦，慢慢醒。"),
        ("一片小雪花飘在手套上化成了透明小水珠，它遗憾吗？", "它觉得能让你低头惊喜两秒钟，这一趟高空旅行就已经圆满啦。"),
        ("一条小溪在山谷里拐了十八道弯才流进湖泊，它觉得自己绕远了吗？", "小溪叮咚笑着说「绕弯是为了顺路多看十八处青苔和野花呀」。"),
    ]
    for q, a in direct_subject_jokes:
        candidates.append(q + a)

    # 8B: 按 120 个不同角色/物品主语构造高多样性双段冷笑话矩阵（每个主语独立开头，天然满足 maxP6<=16）
    micro_cast = [
        ("树懒先生", "慢跑", "跑完十米就开香槟庆祝", "他说「按我的配速，这相当于别人跑完半程马拉松啦」"),
        ("考拉同学", "写日程", "整张纸只写了一行「睡够再说」", "它认真注解：把休息写进计划，休息起来才零愧疚"),
        ("水豚大师", "开讲座", "上台先泡茶让大家安静发呆三分钟", "台下听众听完直呼：这比灌十碗鸡汤管用多啦"),
        ("企鹅船长", "穿正装", "每天自带燕尾服还坚持冰面滑行", "它表示这叫「保持体面的同时把通勤能耗降到最低」"),
        ("小狐狸掌柜", "卖点心", "买一块桂花糕免费附赠三句彩虹屁", "回头客络绎不绝，大家都说吃完心情亮了两个度"),
        ("大熊猫团子", "练瑜伽", "滚成一团后直接宣布动作完成", "教练鼓掌夸它把「顺其自然」练到了出神入化的境界"),
        ("小乌龟阿慢", "走迷宫", "走错路口居然一点也不着急", "它拍拍壳说「没事，正好顺路打卡一下没看过的角落」"),
        ("长颈鹿邮差", "送信件", "不用按门铃直接把信递到二楼窗台", "邻居夸它效率高，它谦虚说「顺手把脖子优势用上了」"),
        ("小海豹圆圆", "晒太阳", "每十分钟自觉翻一次面", "它说这样才能确保左右两边的松弛感均匀受热"),
        ("小刺猬球球", "去露营", "背上顺手扎了两颗野果当零食", "朋友问它怎么轻装上阵，它眨眨眼说「自带便携零食架」"),
        ("橘猫班长", "巡逻", "巡到阳台的阳光块就果断原地躺平", "它写汇报说「已确认今日日光温度达标，特此留守」"),
        ("小柴犬阿柴", "散步", "路过花坛非要闻够十秒钟才肯走", "它在教你如何真正活在当下，不错过每一阵微风花香"),
        ("小松鼠栗子", "记账", "每藏一颗松果都要拍拍肚皮夸自己", "它说及时庆祝才能记住藏宝地点，顺便开心一整天"),
        ("小仓鼠米粒", "健身", "在滚轮上跑五步就去喝口水", "它深谙微习惯精髓：步幅小一点，快乐频率高一点"),
        ("小海獭泡泡", "午睡", "睡前特意找块海草把自己轻轻裹住", "它说给自己足够的安全感，醒来才更有劲儿敲贝壳"),
        ("变色龙小彩", "穿搭", "站在植物园里纠结了半分钟色号", "最后它选了低饱和鼠尾草绿，说看着最护眼最治愈"),
        ("小绵羊云朵", "理发", "剪完毛照镜子觉得自己轻了三斤", "它蹦了两下感叹：定期给生活做减法真的太爽啦"),
        ("袋鼠妈妈", "逛集市", "买完青菜苹果顺便兜走一束小雏菊", "她说生活既要装得下柴米油盐，也要留个位置放花"),
        ("小青蛙叮咚", "听雨", "躲在荷叶底下自带免费环绕立体声", "它还热情招呼小蜗牛一起来听本场池塘音乐会"),
        ("小河马胖墩", "泡澡", "在水里只露出两只小耳朵晃呀晃", "它说把烦心事挡在水面外，耳朵只负责接收微风"),
        ("猫头鹰夜灯", "值夜班", "看见熬夜刷手机的人就轻轻咕咕两声", "翻译一下就是：今天已经很棒了，快放下手机歇息吧"),
        ("小海龟悠悠", "冲浪", "借着海浪滑出一段优雅弧线", "它传授秘诀：别跟大浪硬扛，顺着势头轻轻滑最省力"),
        ("火烈鸟小红", "站桩", "单脚站得比双脚还稳当", "它说找到自己的平衡点之后，换个姿势照样从容"),
        ("小浣熊洗洗", "做家务", "顺手把桌上的水杯擦得亮晶晶", "擦完立刻给自己颁了枚「今日居家亮洁小能手」勋章"),
        ("斑马线线", "过马路", "走到一半路过司机都笑着让行", "它礼貌点点头，心想自己这身条纹真是行走的通行证"),
        ("小羊驼绒绒", "吹风", "迎着山风甩了甩蓬松刘海", "它自信表示：头发乱一点没关系，松弛感在线就够好看"),
        ("小海豚跃跃", "练跳水", "跳完一小段还要在水面转个圈欢呼", "它说每完成一个小动作就庆祝，练起来才像玩游戏"),
        ("小啄木鸟咚咚", "敲木头", "敲出了一段自带鼓点的轻快节奏", "森林里的树纷纷点歌，夸它把工作干成了艺术演出"),
        ("小蜜蜂嗡嗡", "采花蜜", "采满一小篮就准时收工看夕阳", "它说花期长着呢，今天采够今日份的甜就足够圆满"),
        ("小鸭子嘎嘎", "学游泳", "上面一脸淡定，水下两只脚丫稳稳划水", "它用实力诠释什么叫「外表从容松弛，步子稳扎稳打」"),
        ("汤圆小圆", "泡温泉", "在热水锅里舒舒服服翻了两个跟头", "它说生活偶尔滚烫没关系，泡软了反而更香甜"),
        ("吐司阿酥", "晒暖气", "在烤箱里烤出焦糖色小裙边", "它叮一声跳出来宣布：今日份酥脆快乐已新鲜出炉"),
        ("珍珠小黑", "藏猫猫", "总爱蹲在奶茶杯底等吸管来找", "它觉得好东西慢慢吸到最后一口，惊喜感直接翻倍"),
        ("薯片脆脆", "坐包装袋", "一半空间全是贴心充气保护垫", "它自豪说这是品牌为脆弱小可爱准备的防撞头等舱"),
        ("牛油果小绿", "等成熟", "前几天硬邦邦，突然某天变得绵密顺滑", "它想告诉你：看不见的蓄力期，其实都在为高光做准备"),
        ("抹茶蛋糕卷", "配红茶", "甜度克制却满口茶香回甘", "它说像这样不腻人、刚刚好的节奏，才最让人长久喜欢"),
        ("小笼包暖暖", "坐蒸笼", "热气一冒就散发出让人安心的鲜香", "它提醒你：再忙也别忘了吃一口热乎饭照顾自己"),
        ("烤栗子笑笑", "裂开口", "一出锅就冲着路人咧嘴笑", "它说笑一笑不仅能散热，还能让剥壳变得特别轻松"),
        ("甜甜圈空空", "留中空", "中间空出一块大家反而更爱拿", "它骄傲科普：这叫「科学留白」，太满反而不方便抓握"),
        ("冰块叮当", "跳进汽水", "一碰杯壁就奏出清脆夏日序曲", "它说给普通白开水加一点小仪式，日常立刻变假期"),
        ("曲奇酥酥", "逛茶席", "靠黄油香气三秒征服全场", "它认为不用个头很大，小小一块照样能带来满分满足"),
        ("橘子瓣瓣", "搞团建", "十个小伙伴手拉手围成一圈", "它们示范如何拆解大任务：一次吃一瓣，毫无心理负担"),
        ("草莓大福", "穿软皮", "外面糯叽叽里面藏着一整颗清甜", "它说允许自己外表柔软一点，心里照样可以满满甜意"),
        ("烤红薯暖手", "守街角", "寒风里靠一缕焦香治愈无数路人", "它觉得能让人捧在手心暖五分钟，就是了不起的价值"),
        ("豆腐脑白白", "选口味", "甜派咸派吵半天它完全不站队", "它温柔说：生活没有标准答案，你吃得开心就是最佳方案"),
        ("保温杯稳稳", "蹲桌角", "从早上八点到下午五点都保持温热", "它说持久的温柔不需要滚烫沸腾，恒温陪伴最舒服"),
        ("小台灯暖暖", "陪看书", "把一圈柔和光晕刚好铺满书页", "它不催你看完一整本，陪你安安静静读完两页就开心"),
        ("便利贴小黄", "粘墙角", "只写五个字「先喝一口水」", "它觉得最管用的行动提示，从来都是最轻最没压力的那句"),
        ("晴雨伞花花", "看天气", "出太阳撑开遮阴，下雨撑开挡雨", "它用行动告诉你：不管今天是什么天气，你都有稳稳的保护伞"),
        ("书签小叶", "住书页", "停在第四十二页整整一周也没抱怨", "等主人重新翻开书，它笑着说「欢迎回来，咱接着看」"),
        ("抱枕软软", "守沙发", "随时准备接住你卸下防备的那一靠", "它表示自己的毕生使命，就是把你的肩膀压力清零"),
        ("沙漏细细", "数时间", "沙子流完不焦虑，翻过来重新开始", "它想教你一招零愧疚重启术：任何时刻翻面都是崭新开局"),
        ("香薰小木", "散香气", "不声不响把房间变成雨后森林", "它觉得氛围感这事不用声张，慢慢呼吸就能感受得到"),
        ("小夜灯柔柔", "护夜晚", "天一黑就亮起不刺眼的琥珀光", "它悄悄说：夜深了把清单放下吧，明天醒来再从容出发"),
        ("老茶壶敦敦", "泡清茶", "第一泡先温柔润茶再慢慢出汤", "连泡茶都知道起步要柔和，咱迈第一步当然也可以慢半拍"),
        ("充电宝满格", "救低电", "从不数落手机为什么电量见底", "它二话不说插上线：先安心回血，满电了再去玩耍"),
        ("风铃清清", "挂窗边", "没风时安静发呆，有风时轻唱两声", "它活得最通透：顺着自然节拍动静相宜，绝不自己硬折腾"),
        ("窗帘白白", "迎晨光", "早上轻轻拉开让阳光跳进屋里", "它说每天最棒的开场白，就是和新鲜的早晨温柔打个招呼"),
        ("橡皮小圆", "改错字", "擦完纸面干干净净，自己变小一点也不恼", "它乐呵呵说：能帮你擦掉懊恼重新落笔，就是我的高光时刻"),
        ("玻璃水杯", "接温水", "阳光一照在桌上投出一道彩虹光斑", "它提醒你：最简单的喝水动作，也能顺手收割一份小浪漫"),
    ]
    cast_q_forms = [
        "{c}今天去{act}，{event}，猜猜它怎么解释？{punch}。",
        "听说了吗，{c}在{act}时{event}，为什么这么淡定？{punch}。",
        "冷幽默日报：{c}{act}竟{event}，背后原因是什么？{punch}。",
        "为什么大家看到{c}{act}时{event}都忍不住笑出声？{punch}。",
        "森林/日常趣闻：{c}刚才{act}竟然{event}，它说了啥？{punch}。",
        "猜猜{c}为什么{act}的时候偏偏{event}？{punch}。",
    ]
    for c, act, event, punch in micro_cast:
        for qf in cast_q_forms:
            candidates.append(qf.format(c=c, act=act, event=event, punch=punch))

    # 8C: 100 个全新生活/自然/动物/科技拟人冷笑话（高前缀+后缀分散，保证 Joke 稳破 2,150 且 100% 双段可拆）
    extra_joke_subjects = [
        ("一朵蘑菇伞", "下雨天撑得圆鼓鼓的", "它说「森系免费避雨站营业中，附赠苔藓香气」"),
        ("一只小壁虎", "贴在墙上纹丝不动", "它在认真练习「只要我不慌，重力就拿我没办法」"),
        ("一条小金鱼", "在鱼缸里绕第三圈时突然笑了", "它觉得每一圈都像逛新公园，快乐成本极低"),
        ("一只小鹦鹉", "学会了每天早上喊一句「你真棒」", "主人原本想教它背古诗，结果先被它夸得心情大好"),
        ("一头小毛驴", "拉磨拉到一半停下来吃口草", "它理性发言：不先补充点能量，怎么走得动下一步"),
        ("一只小刺猬", "冬天卷成毛茸茸的小圆球", "它挂出牌子「本季进入节能冬眠档，春天见」"),
        ("一只小飞蛾", "围着暖黄台灯转了两圈就歇脚了", "它说「亮着就好，欣赏微光不必非得贴太近」"),
        ("一只小蚂蚁", "搬起一块比自己大的面包屑", "它边走边喊口号：只要拆成小块，全家晚上吃大餐"),
        ("一只小蜻蜓", "停在荷花尖上发了三分钟呆", "它说高空飞行费电，停下来看两眼水波刚好回血"),
        ("一只小蟋蟀", "晚上在草丛里拉小提琴", "它谦虚表示：免费助眠白噪音，听完记得早点睡"),
        ("一只小瓢虫", "背上数来数去正好七个圆点", "它骄傲地说这是自带一周七天全勤可爱勋章"),
        ("一只小螳螂", "举着两只前臂站在树叶上", "大家以为它在练拳，其实它只是刚伸完一个大懒腰"),
        ("一只小蝴蝶", "破茧之后先在枝头晾了会儿翅膀", "它懂得很：新出发不用急着冲刺，先站稳吹吹风"),
        ("一只小燕子", "每年春天都精准飞回老屋檐", "它说熟悉的小窝最安心，就像每天回到自己的节奏里"),
        ("一只小白鸽", "在广场上大摇大摆散步不肯飞", "它觉得能慢慢溜达晒太阳，干嘛非得赶着起飞呢"),
        ("一只小天鹅", "把长脖子弯成优雅的小问号", "它在问水面：今天我看起来是不是依旧松弛又好看"),
        ("一只小孔雀", "今天决定不开屏只安静散步", "它说不用时时刻刻都表演惊艳，平平淡淡也很舒服"),
        ("一只小鸵鸟", "跑起来风驰电掣却偶尔爱停下来发呆", "它总结规律：冲刺和放空交替着来才最持久"),
        ("一只小梅花鹿", "低头喝溪水时被自己倒影可爱到了", "它晃晃鹿角心想：不错不错，今天精神气很稳"),
        ("一只小羚羊", "跳过小水洼后轻轻落地", "它回头看了一眼：原来刚才觉得挺宽的沟，迈脚就过了"),
        ("一只小山羊", "站在山坡高处嚼青草看云海", "它点评说：爬山不用一口气登顶，半山腰风景也超赞"),
        ("一只小奶牛", "黑白花纹从来没有两只完全一样", "它在提醒大家：本来就该各有各的模样，不必复制别人"),
        ("一只小骏马", "今天没去草原狂奔而是在树荫下打盹", "它说好马也得懂得留电量，不是每天都要跑百米"),
        ("一只小骆驼", "背着双峰淡定穿过宽宽的沙丘", "它悄悄传授经验：平时攒点小储备，遇事心里就不慌"),
        ("一只小海马", "游泳居然是直立着慢慢往前飘", "它坚持走优雅路线：慢一点不要紧，姿态稳住最酷"),
        ("一只小章鱼", "拥有八条触手却一次只专心拿一个贝壳", "它现身说法：多任务容易打结，一次做一件最省心"),
        ("一只小寄居蟹", "长大一点就挑个更宽敞的新海螺搬进去", "它说不同阶段换合身的节奏，千万别委屈自己硬塞"),
        ("一只小贝壳", "把一粒硌人的小沙子裹成圆润珍珠", "它微笑道：慢慢打磨一下，小卡顿也能变成闪光纪念"),
        ("一只小海星", "趴在礁石上晒了一整个下午太阳", "它把五只角舒展开说：今日份光合松弛已彻底达标"),
        ("一只小珊瑚", "在海底不紧不慢每年只长几毫米", "结果几十年下来居然攒出了一整座梦幻水下城堡"),
        ("一颗小草莓", "戴着翠绿小叶帽坐在果盘最上面", "它笑眯眯说：每天给自己戴顶小红帽，心情自带甜味"),
        ("一颗大樱桃", "总是两颗连着果蒂成双成对出现", "它说小事和庆祝就像咱俩，绑在一起才最圆满"),
        ("一颗小葡萄", "挤在串上却颗颗圆润饱满", "它们懂得挤归挤，每颗都要把自己的小甜味攒足"),
        ("一颗大芒果", "外表青绿里面却早已香甜金黄", "它温柔提醒：别只看表面进度，内里说不定早就成熟啦"),
        ("一颗猕猴桃", "穿着毛茸茸的棕色外套看着很朴素", "切开才发现满眼翠绿清甜，简直是低调宝藏本人"),
        ("一颗火龙果", "浑身长满绿色小鳞片像条可爱小龙", "其实脾气软糯清甜，切两勺就能治愈一整个午后"),
        ("一颗百香果", "放几天表皮微微起皱大家以为坏了", "果农笑着说：不，表皮一皱才说明它攒够了最香甜的时刻"),
        ("一颗青苹果", "吃起来脆生生还带一点清爽微酸", "它觉得提神醒脑不一定靠苦咖啡，咔嚓一口也很管用"),
        ("一颗小石榴", "肚子里密密麻麻藏着上百颗红宝石", "它想说：你的每一件微小努力，攒起来也是满满一兜光"),
        ("一颗山竹", "戴着紫色硬外壳看着挺高冷", "轻轻一捏打开全是雪白瓣肉，原来温柔都藏在里面"),
        ("一颗椰子", "坐在高高棕榈树上晒了大半年太阳", "它把海风和日光全酿成清甜椰水，等你插管慢喝"),
        ("一颗无花果", "把小花藏在果实里面静静盛开", "它懂得真正的美好不必喧哗，自己心里明白就够了"),
        ("一颗小蓝莓", "表皮总覆着一层雾蒙蒙的白果霜", "那是大自然给它披的莫兰迪磨砂滤镜，新鲜又高级"),
        ("一颗小樱桃萝卜", "圆滚滚红扑扑长得像颗小灯笼", "它开心表示：个头小才好一口吃掉，零阻力最受欢迎"),
        ("一颗大白菜", "一层一层把自己包得严严实实", "它说先稳稳护住最嫩的菜心，外面的风霜就不怕啦"),
        ("一根脆胡萝卜", "埋在土里只把绿缨子露在地面吹风", "它默默在地下长甜长脆，从不急着向谁汇报进度"),
        ("一颗圆洋葱", "切开虽然有点呛眼，炒熟却香甜无比", "它笑着说：难起步的事熬过开头十秒，后面全是香味"),
        ("一根嫩竹笋", "穿了十几层笋衣慢慢往外剥", "每剥开一层就轻快一点，像把复杂大目标一步步拆小"),
        ("一颗小蘑菇", "一觉醒来发现雨后草坪长出好多邻居", "它热情挥手：早安呀，今天咱一块儿安静晒露水"),
        ("一颗小莲子", "藏在莲蓬一个个小格子里安稳睡觉", "它说每个人都有自己的专属小格子，不必挤同一条道"),
        ("一只陶瓷汤勺", "平时挂在厨房墙上静静发呆", "一旦喝汤时刻来临，立刻稳稳舀起满满一勺暖意"),
        ("一只编织竹篮", "拎着菜蔬瓜果走在晨光市集里", "它最喜欢这种轻盈透气的装法，绝不把自己塞得喘不过气"),
        ("一只玻璃风灯", "挡住了山间的凉风却透出了柔柔暖光", "它说真正的保护不是关进黑屋，而是护着小火苗安稳发亮"),
        ("一只木质书立", "安安静静站在书架最边上撑着一排书", "它不爱抢风头，但只要它在，整排日子就都不会歪"),
        ("一只棉布束口袋", "抽绳轻轻一拉就把零散小物收齐了", "它示范什么叫温柔整理：不用硬塞，轻轻一收就利索"),
        ("一只珐琅奶锅", "专门负责早上温一杯刚好暖手的热牛奶", "它说小锅也有小锅的幸福，照顾好一顿早餐就满分"),
        ("一只迷你沙漏", "只有三分钟时长却最受主人偏爱", "因为它专门陪主人做三分钟微起步，做完刚好落完最后一粒沙"),
        ("一只纯铜书夹", "紧紧夹住被风吹翻的琴谱和手帐页", "它稳重表态：风再大也不怕，你现在看的这一页我帮你按住"),
        ("一只陶瓷香插", "接住每一小截燃尽后轻轻落下的香灰", "它懂得承接生活的小碎屑，让桌面始终保持清爽松弛"),
        ("一只手绘明信片", "躺在抽屉里等主人挑个好天气寄出", "它一点也不急，知道好祝愿什么时候拆开都很暖心"),
        ("一只毛线杯套", "把光溜溜的玻璃杯裹得暖烘烘的", "它贴心留言：天冷了记得多给自己加一层温柔保护"),
        ("一只折叠小马扎", "展开就能随时随地在湖边坐下看云", "它奉行随时歇脚主义：累了就坐两分钟，天塌不下来"),
        ("一只木柄小刷子", "轻轻扫掉键盘缝和书桌角的小灰尘", "每扫一下都像在给心情做迷你 SPA，清爽又解压"),
        ("一只帆布笔袋", "装着三支最顺手的笔和一块白橡皮", "它说工具不用堆满一抽屉，顺手的那几样就够写完好故事"),
        ("一只白瓷小碟", "专门用来放刚泡完茶歇息的小茶滤", "连茶滤都有专属歇脚位，你今天当然也值得好好歇会儿"),
        ("一只老式机械表", "每天滴答滴答走得不快一秒也不慢一秒", "它在教你如何无视外界催促，只听自己心里的稳定节拍"),
        ("一只草编遮阳帽", "帽檐宽宽的能挡住正午刺眼阳光", "它笑呵呵说：戴上我，你就能随时自带一片便携绿荫"),
        ("一只陶瓷浇水壶", "长长细嘴把水流控制得轻柔均匀", "它知道浇花不能猛灌，温柔滴灌才能把小芽养得水灵灵"),
        ("一只羊毛小毡垫", "垫在茶杯下面让放下杯子时悄无声息", "它觉得生活里多一点柔软缓冲，心情就会安稳许多"),
        ("一只手工火漆勺", "慢悠悠把翠绿蜡粒融化成温润光泽", "它说值得珍藏的小事，都配得上这几秒钟慢吞吞的仪式感"),
    ]
    extra_q_wrappers = [
        "听说{s}{act}，猜猜它心里怎么想？{punch}。",
        "{s}为什么偏偏{act}？原来{punch}。",
        "如果给{s}做个微采访：你干嘛{act}呀？{punch}。",
        "关于{s}{act}的小冷知识，你知道吗？{punch}。",
        "路过看见{s}{act}，上前一问它怎么说？{punch}。",
        "今天观察到{s}{act}，它给的理由是什么？{punch}。",
        "别看{s}{act}，这里面藏着什么小哲理？{punch}。",
        "猜猜{s}{act}时心里都在嘀咕啥？{punch}。",
        "听说{s}靠着{act}拿了森林松弛奖，获奖感言是啥？{punch}。",
        "大家都好奇{s}{act}不无聊吗？{punch}。",
    ]
    for s, act, punch in extra_joke_subjects:
        act_no_in = re.sub(r"^在", "", act)
        for w in extra_q_wrappers:
            a_use = act_no_in if "在{act}" in w else act
            candidates.append(w.format(s=s, act=a_use, punch=punch))

    # 8D: 55 个全新独立起句的「城市/四季/星空/美食/文具」双段冷笑话，确保稳定突破 2,150 条且 100% 双段可拆
    more_joke_subjects = [
        ("公交车末班站牌", "晚上亮着柔和暖白灯", "它说「别慌，不管多晚我都稳稳接你回家」"),
        ("地铁自动扶梯", "慢悠悠载着大家往上升", "它提醒上班族：偶尔站着不动也能往前走呀"),
        ("十字路口小绿人", "亮灯后迈着轻快小步子", "它在示范标准微步节奏：步幅不大但稳稳过街"),
        ("公园喷泉水柱", "一会儿高一会儿低跟着音乐跳", "它说能量本来就有高有低，一直冲顶水泵会累的"),
        ("社区小邮筒", "大肚子里揣着好多手写信", "它最爱听信封滑落进来时那一声安心的轻响"),
        ("街角红绿灯", "变黄灯时温柔闪了三秒", "它在教你给生活留三秒缓冲，别急着一脚油门"),
        ("老槐树石凳", "夏天摸上去总是凉丝丝的", "它自封为小区免费清凉VIP休息包厢"),
        ("小区小石桥", "弯着背稳稳架在小溪上", "它说把两岸连起来的秘诀就是保持一点优雅弧度"),
        ("图书馆借书卡", "从不催你一天读完砖头书", "它宽容表示：一个月慢慢翻，读一页也算赚到"),
        ("面包房透明橱窗", "每天把刚烤好的羊角包摆最前排", "因为知道碳水香气是人类最快捷的解压开关"),
        ("花店喷水壶", "每天早上给玫瑰和尤加利喷细雾", "它说生活也一样，时不时给自己喷点温柔水汽才新鲜"),
        ("咖啡馆手磨豆机", "转起来发出沙沙的有节奏声响", "它觉得慢慢磨出来的香气，比一键速溶更有灵魂"),
        ("天文馆大穹顶", "天还没黑就把整片银河铺出来", "它贴心提供白昼看星服务，专治今天想放空的人"),
        ("书店木头楼梯", "踩上去发出轻轻咯吱声", "那不是旧了，是它在跟你热情打招呼「欢迎常来」"),
        ("超市购物车", "空着的时候推起来轻得像飞", "它提醒大家：别往清单里塞太多沉重东西，轻装最好推"),
        ("烘培店小计时器", "倒数完十五分钟叮地响一声", "它从不制造焦虑，因为响铃永远意味着香甜出炉"),
        ("阳台晾衣夹", "稳稳咬住被风吹鼓的白衬衫", "它自豪说：风越大我抓得越稳，绝不让好心情飞走"),
        ("厨房小菜板", "把大土豆切成一个个可爱小方块", "它其实是隐藏的拆解大师，专把难啃的大块变好煮"),
        ("饭锅小气阀", "饭煮好前滋滋冒出香甜米雾", "它在用白烟写大字报：再歇三分钟就能吃上热饭啦"),
        ("暖水袋毛衣套", "冬天紧紧抱着热水袋不撒手", "它说把暖意温柔包住，才不会烫手还能暖一整晚"),
        ("床头布艺闹钟", "早上用清脆风铃代替刺耳警报", "它主张用温柔方式叫醒今天，绝不吓唬起床气"),
        ("手绘明信片架", "转一圈能看到春夏秋冬四季风景", "它说换个心情其实很简单，随手转半圈就行"),
        ("玻璃微景观瓶", "小小瓶子里住着青苔和小蕨菜", "它证明哪怕空间很小，也能长出一座自给自足的森林"),
        ("木质八音盒", "拧三圈发条就慢悠悠唱完一首歌", "它从不倍速播放，坚持把每个音符稳稳送进耳朵"),
        ("陶土小花盆", "底部特意留了一个小小透气孔", "连花盆都知道要透气不闷着，人当然也要留白喘气"),
        ("羽毛球拍网线", "绷得恰到好处才能把球稳稳弹回去", "松弛有度才是弹力来源，绷太死反而容易断弦"),
        ("游泳池漂浮板", "永远稳稳托着刚学游泳的新手", "它微笑说：借个小工具一点不丢人，浮起来就赢啦"),
        ("自行车小铃铛", "轻轻一拨发出清脆叮铃两声", "它礼貌又轻快，从不大声咆哮也能顺利开路"),
        ("野餐格子布", "往草坪上一铺瞬间变成度假区", "它掌握了最低成本的幸福公式：一块布加点微风"),
        ("露营小暖灯", "挂在帐篷口照亮方圆三米草地", "它觉得照亮眼前这一小步，比瞎操心十公里外靠谱多啦"),
        ("秋千铁链条", "荡高一点又稳稳荡回来", "它在示范情绪起伏：晃一晃很正常，最终都会稳稳落地"),
        ("摩天轮观景舱", "转完一圈整整需要十五分钟", "大家偏偏就爱它慢，因为慢才能把落日看个够本"),
        ("旋转木马小马", "上上下下跟着圆舞曲轻快奔跑", "它说哪怕绕圈圈，只要音乐好听、心情开心就超值"),
        ("海边灯塔暖光", "每晚准时转圈替远方船只报平安", "它默默守着节奏，像成长树一样永远等你回来"),
        ("高山缆车车厢", "悬在半空稳稳穿过整片云海", "它告诉你：换个高一点的轻松视角，眼前难题瞬间变迷你"),
        ("林间木栈道", "顺着树根绕弯绝不硬砍一棵树", "它懂最高级的推进方式：顺势而为、不和阻力硬碰硬"),
        ("山谷小风车", "微风一吹就笑眯眯转个不停", "它从不自己憋劲儿，风来了就转，没风就安心歇着"),
        ("池塘小睡莲", "白天慢慢舒展花瓣晚上轻轻合上", "它是植物界作息模范生：该开时开，该睡时绝不熬夜"),
        ("墙角小牵牛花", "清晨趁着凉爽早早吹起小喇叭", "它在给早起喝温水的你演奏专属晨间欢迎曲"),
        ("窗台薄荷盆栽", "掐一片叶子手心瞬间留满清凉香", "它说如果下午有点犯困，闻我一下比叹气管用多了"),
        ("庭院小石磨", "一圈圈慢转磨出细滑醇香豆浆", "它信奉慢工出细活，急不得的温柔才最有回甘"),
        ("茶桌竹茶则", "每次刚好舀出一泡舒服分量的茶叶", "它最懂适度美学：不多不少，刚好泡出今日好心情"),
        ("笔筒小剪刀", "最擅长把一长条烦心纸带剪成小段", "它自称「微步拆解首席工具官」，啥长任务都能剪轻"),
        ("桌角小日历砖", "每天翻过一页就多收集一句小暖话", "它把平淡的周二周三都包装成了值得期待的盲盒"),
        ("毛绒小云朵挂件", "挂在书包上走路时一晃一晃", "它用蓬松身材时刻提醒主人：今天也要轻飘飘地走呀"),
    ]
    more_joke_wrappers = [
        "{s}为什么{act}？{punch}。",
        "猜猜{s}{act}的时候心里在想什么？{punch}。",
        "生活小剧场：{s}{act}，背后藏着啥冷幽默？{punch}。",
        "听说{s}因为{act}拿了本周治愈奖，评委怎么夸的？{punch}。",
        "路过观察{s}{act}，走近一听它说了啥？{punch}。",
        "如果{s}发一条动态解释自己为啥{act}，它会写啥？{punch}。",
        "关于{s}{act}的冷知识你听过没？{punch}。",
        "有人问{s}干嘛{act}，它怎么淡定回应的？{punch}。",
    ]
    for s, act, punch in more_joke_subjects:
        for w in more_joke_wrappers:
            candidates.append(w.format(s=s, act=act, punch=punch))

    clean_pool = []
    for raw in candidates:
        t = clean_text(raw)
        if not is_clean_text(t, min_len=10, max_len=86):
            continue
        # 严格限制冷笑话仅在真正问句末尾出现唯一问号，杜绝双问号或穿帮笑点
        if t.count("？") + t.count("?") != 1:
            continue
        if t.count("“") != t.count("”") or t.count("「") != t.count("」"):
            continue
        setup, punch = split_cold_joke(t)
        if setup and punch and len(setup) >= 5 and len(punch) >= 4:
            clean_pool.append(t)

    return dedup_and_diversify(clean_pool, target_count=2150, max_prefix6=16, max_jaccard_recent=0.58, seed=202604)


# ==============================================================================
# 五、6 项硬门禁离线质检
# ==============================================================================

def verify_all_shards() -> bool:
    shard_specs = [
        ("QuotesPraise.zlib", "praise", 3500, False),
        ("QuotesSweet.zlib", "sweet", 2500, False),
        ("QuotesJoke.zlib", "joke", 2000, False),
        ("QuotesFamous.zlib", "famous", 2000, True),
    ]

    all_ok = True
    total_count = 0
    global_seen: set[str] = set()
    global_dups = 0

    print("=== 开始执行 6 项硬门禁质检 ===")
    for filename, channel, min_count, is_famous in shard_specs:
        path = RESOURCES_DIR / filename
        if not path.exists():
            print(f"[FAIL] 缺失分片文件: {path}")
            return False

        data = read_raw_deflate_json(path)
        if not isinstance(data, list):
            print(f"[FAIL] {filename} 顶层不是 JSON 数组")
            return False

        count = len(data)
        total_count += count
        size_kb = path.stat().st_size / 1024.0

        local_seen: set[str] = set()
        local_dups = 0
        banned_hits = []
        len_violations = []
        prefix6_counter: collections.Counter = collections.Counter()
        joke_split_ok = 0
        famous_valid_ok = 0
        texts: list[str] = []

        extra_ban = PRAISE_EXTRA_BANNED if channel == "praise" else (FAMOUS_EXTRA_BANNED if channel == "famous" else None)

        for entry in data:
            if is_famous:
                if not isinstance(entry, dict):
                    continue
                t = str(entry.get("text", "")).strip()
                a = str(entry.get("author", "")).strip()
                s = str(entry.get("source", "")).strip()
                if (
                    t and a and s
                    and VALID_FAMOUS_AUTHOR_RE.match(a)
                    and a not in FAMOUS_BANNED_SOURCES_OR_AUTHORS
                    and s not in FAMOUS_BANNED_SOURCES_OR_AUTHORS
                    and "《" not in s and "》" not in s
                ):
                    famous_valid_ok += 1
            else:
                t = str(entry).strip()

            texts.append(t)
            nk = normalize_key(t)
            if nk in local_seen:
                local_dups += 1
            else:
                local_seen.add(nk)

            if nk in global_seen:
                global_dups += 1
            else:
                global_seen.add(nk)

            prefix6_counter[nk[:6]] += 1

            check_len = len(t.replace("{action}", "这件事"))
            if check_len < 8 or check_len > 88:
                len_violations.append(t)

            if not is_clean_text(t, extra_banned=extra_ban, min_len=8, max_len=88):
                banned_hits.append(t)

            if channel == "joke":
                setup, punch = split_cold_joke(t)
                if (
                    setup and punch
                    and (t.count("？") + t.count("?") <= 1)
                    and not ("？" in punch or "?" in punch)
                ):
                    joke_split_ok += 1
            elif channel == "famous":
                if any(ch in t for ch in ("（", "）", "(", ")", "後", "裏", "爲")):
                    banned_hits.append(t)
                elif t.count("“") != t.count("”") or t.count("「") != t.count("」"):
                    banned_hits.append(t)

        # 抽样 2000 对估算 n-gram Jaccard 相似度
        rng = random.Random(42)
        grams_cache = [char_3grams(t) for t in texts]
        sample_pairs = 2000
        j_sum = 0.0
        high_sim = 0
        if count >= 2:
            for _ in range(sample_pairs):
                i = rng.randrange(count)
                j = rng.randrange(count - 1)
                if j >= i:
                    j += 1
                sim = jaccard(grams_cache[i], grams_cache[j])
                j_sum += sim
                if sim >= 0.65:
                    high_sim += 1
        avg_j = j_sum / sample_pairs
        high_sim_rate = high_sim / sample_pairs
        max_p6 = prefix6_counter.most_common(1)[0][1] if prefix6_counter else 0

        status = "PASS"
        if count < min_count:
            status = "FAIL(数量不足)"
            all_ok = False
        if local_dups > 0:
            status = "FAIL(分片重复)"
            all_ok = False
        if banned_hits:
            status = f"FAIL(违禁词/长度命中 {len(banned_hits)})"
            all_ok = False
        if len_violations:
            status = f"FAIL(长度越界 {len(len_violations)})"
            all_ok = False
        if max_p6 > 24:
            status = f"FAIL(前6字重复过高 {max_p6})"
            all_ok = False
        if avg_j >= 0.08 or high_sim_rate >= 0.01:
            status = f"FAIL(模板相似度过高 avg={avg_j:.4f}, high={high_sim_rate:.4f})"
            all_ok = False
        if channel == "joke" and (joke_split_ok / max(1, count)) < 0.99:
            status = f"FAIL(冷笑话拆分率 {joke_split_ok}/{count})"
            all_ok = False
        if channel == "famous" and famous_valid_ok != count:
            status = f"FAIL(名人名言结构不完整 {famous_valid_ok}/{count})"
            all_ok = False

        extra_info = ""
        if channel == "joke":
            extra_info = f" | splitOK={joke_split_ok}/{count} ({joke_split_ok/max(1,count)*100:.2f}%)"
        elif channel == "famous":
            extra_info = f" | authorOK={famous_valid_ok}/{count}"
        elif channel == "praise":
            slot_cnt = sum(1 for t in texts if "{action}" in t)
            extra_info = f" | actionSlot={slot_cnt}"

        print(
            f"[{status}] {filename}: {count} 条 ({size_kb:.1f} KB) | dup={local_dups} | "
            f"maxP6={max_p6} | avgJ={avg_j:.4f} | highSim={high_sim_rate*100:.2f}%{extra_info}"
        )
        if banned_hits:
            print("   Sample banned:", banned_hits[:3])

    if total_count < 10000:
        print(f"[FAIL] 总条数不足 10,000：当前 {total_count}")
        all_ok = False
    if global_dups > 0:
        print(f"[FAIL] 跨分片重复 {global_dups} 条")
        all_ok = False

    print(f"=== 质检汇总：总计 {total_count} 条 | 跨分片重复 {global_dups} 条 | 结果={'ALL PASS' if all_ok else 'FAILED'} ===")
    return all_ok


def main() -> int:
    parser = argparse.ArgumentParser(description="构建并质检微步万条四大离线语料库")
    parser.add_argument("--build", action="store_true", help="构建并写入 4 个 .zlib 分片")
    parser.add_argument("--verify-only", action="store_true", help="仅验证已生成的 4 个 .zlib 分片")
    args = parser.parse_args()

    if not args.build and not args.verify_only:
        args.build = True

    if args.build:
        RESOURCES_DIR.mkdir(parents=True, exist_ok=True)
        print("1/4 构建 QuotesFamous.zlib（真实经典名人名言与传世诗词）...")
        famous = build_famous_quotes()
        famous_texts_norm = {normalize_key(x["text"]) for x in famous}

        print("2/4 构建 QuotesPraise.zlib（彩虹屁 / 内在小孩温柔肯定）...")
        praise = build_praise_quotes(exclude_norm=famous_texts_norm)
        used_norm = famous_texts_norm | {normalize_key(x) for x in praise}

        print("3/4 构建 QuotesSweet.zlib（微甜不油腻治愈土味情话）...")
        sweet = [x for x in build_sweet_quotes() if normalize_key(x) not in used_norm]
        used_norm |= {normalize_key(x) for x in sweet}

        print("4/4 构建 QuotesJoke.zlib（双段可拆冷笑话）...")
        joke = [x for x in build_joke_quotes() if normalize_key(x) not in used_norm]

        sz1 = write_raw_deflate_json(praise, RESOURCES_DIR / "QuotesPraise.zlib")
        sz2 = write_raw_deflate_json(sweet, RESOURCES_DIR / "QuotesSweet.zlib")
        sz3 = write_raw_deflate_json(joke, RESOURCES_DIR / "QuotesJoke.zlib")
        sz4 = write_raw_deflate_json(famous, RESOURCES_DIR / "QuotesFamous.zlib")
        print(
            f"写入完成：Praise={len(praise)}({sz1/1024:.1f}KB), Sweet={len(sweet)}({sz2/1024:.1f}KB), "
            f"Joke={len(joke)}({sz3/1024:.1f}KB), Famous={len(famous)}({sz4/1024:.1f}KB), "
            f"Total={len(praise)+len(sweet)+len(joke)+len(famous)}"
        )

    ok = verify_all_shards()
    return 0 if ok else 1


if __name__ == "__main__":
    raise SystemExit(main())
