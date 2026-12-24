#!/usr/bin/env python3
"""Озвучує Vymova ZH: читає lib/src/*.dart і створює файли, яких ще нема.

  python3 tools/audio/make_audio.py --kokoro ТЕКА --words ТЕКА --syllables ТЕКА

  --kokoro     розпакована модель kokoro-multi-lang-v1_1 (випуск tts-models
               у github.com/k2-fsa/sherpa-onnx), Apache-2.0
  --words      записи слів <слово>.mp3 (audio-cmn, Yue Tan, CC BY-SA 4.0);
               якого слова нема, те озвучує Kokoro
  --syllables  записи складів cmn-<склад><тон>.mp3 (audio-cmn, Chen Wang)

Голоси вибрав Ігор 23.12.2026: жінка zf_047 (30), чоловік zm_082 (95).

Kokoro запускаємо напряму через onnxruntime, а не через sherpa-onnx: та
додає зайвий склад на початку («不老师» замість «老师»). Склади беремо з
піньїню в даних, тож модель не вгадує читання ієрогліфів.

Потрібно: pip install numpy scipy onnxruntime pypinyin; ffmpeg з libopus.
"""
import argparse
import re
import subprocess
from collections import Counter, defaultdict
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / 'lib' / 'src'
OUT = ROOT / 'assets' / 'audio'
WOMAN, MAN = 30, 95

MARKS = {c: (p, i + 1) for p, row in {
    'a': 'āáǎà', 'e': 'ēéěè', 'i': 'īíǐì', 'o': 'ōóǒò', 'u': 'ūúǔù',
    'ü': 'ǖǘǚǜ'}.items() for i, c in enumerate(row)}


def numbered(s):
    tone, out = 5, ''
    for c in s:
        p, t = MARKS.get(c, (c, None))
        out += p
        tone = t or tone
    return out + str(tone)


def is_han(c):
    return '\u4e00' <= c <= '\u9fff'


class Kokoro:
    def __init__(self, folder):
        import onnxruntime as ort
        from pypinyin import Style, lazy_pinyin
        f = Path(folder)
        self.tokens = {}
        for line in open(f / 'tokens.txt', encoding='utf8'):
            a, b = line.rstrip('\n').rsplit(' ', 1)
            self.tokens[a or ' '] = int(b)
        seen = defaultdict(Counter)
        for line in open(f / 'lexicon-zh.txt', encoding='utf8'):
            w, *p = line.split()
            if len(w) == 1 and p and p[-1] in '12345':
                q = lazy_pinyin(w, style=Style.TONE3, neutral_tone_with_five=True, v_to_u=True)[0]
                if q[-1] == p[-1]:
                    seen[q[:-1]][''.join(p[:-1])] += 1
        self.phones = {k: v.most_common(1)[0][0] for k, v in seen.items()}
        self.phones.setdefault('shei', 'ㄕㄟ')  # 谁: словник знає лише shuí
        self.phones.setdefault('dei', 'ㄉㄟ')  # 得 «мусити»
        self.phones['o'] = 'ㄡ'  # 哦: з ㄛ модель читає yo
        self.voices = np.fromfile(f / 'voices.bin', 'float32').reshape(103, -1, 1, 256)
        o = ort.SessionOptions()
        o.intra_op_num_threads = 4
        self.net = ort.InferenceSession(str(f / 'model.onnx'), o)

    def text(self, zh, pinyin, vocab):
        """Слова через «/», тони з урахуванням двох третіх поруч."""
        syl = [numbered(s) for s in pinyin.split()]
        assert len(syl) == sum(map(is_han, zh)), (zh, pinyin)
        out, k, i = '', 0, 0
        while i < len(zh):
            if not is_han(zh[i]):
                out = out.rstrip('/') + {'，': ',', '？': '?', '！': '!'}.get(zh[i], '.')
                i += 1
                continue
            n = next(n for n in (4, 3, 2, 1) 
                     if n == 1 or (i + n <= len(zh) and zh[i:i + n] in vocab))
            for j in range(k, k + n):
                s = syl[j]
                pos = i + j - k
                joined = pos + 1 < len(zh) and is_han(zh[pos + 1])
                if s[-1] == '3' and joined and syl[j + 1][-1] == '3':
                    s = s[:-1] + '2'
                out += self.phones[s[:-1]] + s[-1]
            out += '/'
            k += n
            i += n
        out = out.rstrip('/')
        return out if out[-1] in '.?!' else out + '.'

    def say(self, phones, voice, speed=0.9):
        ids = [self.tokens[c] for c in phones]
        a = self.net.run(None, {
            'tokens': np.array([[0, *ids, 0]], dtype=np.int64),
            'style': self.voices[voice][min(len(ids), 509)],
            'speed': np.array([speed], 'float32')})[0].squeeze()
        return a, 24000


def load(path):
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', str(path), '-ac', '1', '-ar',
                          '24000', '-f', 'f32le', '-'], capture_output=True, check=True).stdout
    return np.frombuffer(raw, 'float32').copy(), 24000


def save(name, audio, rate):
    from scipy.signal import butter, sosfiltfilt
    # Без гулу й зсуву, без тиші на краях, однакова гучність.
    x = sosfiltfilt(butter(2, 60, 'hp', fs=rate, output='sos'), audio)
    k = rate // 100
    e = np.sqrt(np.convolve(x ** 2, np.ones(k) / k, 'same'))
    on = np.where(e > e.max() * 0.02)[0]
    x = x[max(0, on[0] - 6 * k):on[-1] + 12 * k]
    fade = np.minimum(1, np.minimum(np.arange(len(x)), np.arange(len(x))[::-1]) / (2 * k))
    x = x * fade
    x *= 0.09 / np.sqrt(np.mean(x[np.abs(x) > 0.1 * np.abs(x).max()] ** 2)) * 1.6
    x = np.clip(x * min(1, 0.95 / np.abs(x).max()), -1, 1).astype('float32')
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(rate), '-ac', '1',
                    '-i', '-', '-c:a', 'libopus', '-b:a', '32k', str(OUT / f'{name}.ogg')],
                   input=x.tobytes(), check=True)


# Слово записане не так, як його вчимо: у слухавку кажуть wéi, а в записі wèi.
AS_SYLLABLE = {'喂': 'wei2', '划': 'hua2', '背': 'bei1', '数': 'shu3', '假': 'jia3', '当': 'dang1',
               '转': 'zhuan3', '待': 'dai4', '场': 'chang3', '调': 'tiao2', '代': 'dai4', '较': 'jiao4'}


# Запасний шлях: 235 із цих слів тепер вирізано з живих фраз (cut_aishell.py).
# Записів цілого слова нема, тож складаємо з частин одного диктора: зі слів
# (Yue Tan) або зі складів (Chen Wang), не змішуючи голосів.
JOINED = {
    '早上': 'zao3 shang4*', '玩': 'wan2', '好玩': 'hao3 wan2', '好听': '好 听', '面条': 'mian4 tiao2',
    '一点': 'yi4 点', '有点': 'you2 dian3', '下雨': '下 雨', '超市': '超 市',
    '出租车': '出租 车', '打电话': '打 电话', '手机': '手 机', '说话': '说 话',
    '做饭': '做 饭', '开车': '开 车', '家人': '家 人', '男朋友': '男 朋友',
    '白色': '白 色', '黑色': '黑 色', '红色': '红 色', '绿色': '绿 色', '绿茶': '绿 茶',
    '奶茶': '奶 茶', '药店': '药 店', '洗手间': 'xi2 shou3 jian1', '一会': 'yi2 hui4',
    '男孩': 'nan2 hai2', '女孩': 'nv3 hai2', '小孩': 'xiao3 hai2', '小时候': '小 时候',
    '走路': '走 路', '公交车': '公 交 车', '打车': '打 车', '机票': '机 票',
    '门票': '门 票', '上网': '上 网', '网上': '网 上', '打开': '打 开',
    '快要': '快 要', '出国': '出 国',
    '方便面': '方便 面', '矿泉水': '矿 泉 水', '外卖': '外 卖', '冰箱': '冰 箱',
    '卫生间': 'wei4 sheng1 jian1', '搬家': '搬 家', '小区': '小 区',
    '短裤': 'duan3 ku4', '大熊猫': '大 熊猫', '开花': '开 花', '高铁': '高 铁',
    '晚点': 'wan2 dian3', '相机': 'xiang4 ji1', '信用卡': '信用 卡', '银行卡': '银行 卡',
    '姐妹': 'jie3 mei4', '男生': '男 生', '女生': '女 生', '笔记本': '笔记~ 本',
    '邮件': 'you2 jian4', '邮箱': 'you2~ xiang1', '网站': '网 站',
    '休假': '修 jia4', '工作日': '工作 日',
    '关机': '关 机', '开机': '开 机', '分开': '分 开', '收到': '收 到', '受到': '受~ 到',
    '得分': 'de2 fen1', '过节': '过 节', '路边': '路 边', '班级': '班 级',
    '耳机': 'er3 ji1', '关注': 'guan1 zhu4', '身高': '身 高', '难听': '难 听',
    '父母': 'fu4 mu3', '男士': 'nan2 shi4', '红包': 'hong2 bao1',
    '晚安': 'wan3 an1', '降温': 'jiang4 wen1', '零下': 'ling2 xia4',
    '环保': 'huan2 bao3', '互联网': 'hu4 lian2 wang3', '网页': 'wang3 ye4',
    '网址': 'wang2 zhi3', '网友': 'wang2 you3', '视频': 'shi4 贫',
    '短信': 'duan3 xin4', '密码': 'mi4 ma3', '发送': 'fa1 song4',
    '回复': 'hui2 fu4', '查看': 'cha2~ kan4', '查找': 'cha2~ zhao3',
    '打印': 'da3 yin4', '表格': '表 格', '身份证': 'shen1 fen4 zheng4',
    '说明书': 'shuo1 ming2 shu1', '电视剧': '电视 剧', '快递': 'kuai4 di4',
    '好笑': 'hao3 xiao4', '难忘': 'nan2 wang4', '市区': 'shi4 qu1',
    '亚洲': 'ya4 zhou1', '十字路口': 'shi2 zi4 lu4 kou3', '停车': 'ting2 che1',
    '停车场': 'ting2 che1 chang3', '堵车': 'du3 che1', '加油站': 'jia1 you2 zhan4',
    '交警': '教 井', '大巴': 'da4 ba1', '乘坐': 'cheng2~ zuo4',
    '大厅': 'da4 ting1', '景点': 'jing2 dian3', '盒子': 'he2 zi4*',
    '点头': 'dian3 tou2', '体检': 'ti2 jian3', '健身': 'jian4 shen1',
    '健身房': 'jian4 shen1 fang2', '人数': 'ren2 shu4', '最终': 'zui4 zhong1',
    '听力': 'ting1 li4', '词语': 'ci2 yu3', '试题': '试~ 题',
    '期中': 'qi1 zhong1', '期末': 'qi1 mo4', '考生': '考~ 生',
    '师生': '师 生', '本科': 'ben3 ke1', '硕士': 'shuo4~ shi4',
    '毕业生': 'bi4 ye4 升', '举例': 'ju3 li4', '打工': 'da3 gong1',
    '应聘': 'ying4 pin4', '面试': 'mian4 shi4', '负责人': 'fu4 ze2 ren2',
    '管理': 'guan2 理', '厂': 'chang3', '时间表': 'shi2 jian1 biao3',
    '打印机': 'da3 yin4 ji1', '小吃': '小 吃', '零食': 'ling2 shi2',
    '早餐': '早 餐', '午餐': '五 餐', '美食': 'mei3 shi2',
    '果汁': 'guo3 zhi1', '酸奶': 'suan1 nai3', '葡萄酒': '葡萄 酒',
    '月饼': 'yue4 bing3*', '购物': 'gou4 wu4', '打折': 'da3 zhe2',
    '低价': 'di1 jia4', '高价': 'gao1 jia4', '收费': 'shou1 fei4',
    '结账': 'jie2 zhang4', '零花钱': 'ling2 hua1 qian2', '毛衣': 'mao2 yi1',
    '皮鞋': 'pi2 xie2', '外套': 'wai4 tao4', '推出': 'tui1 chu1',
    '登机': 'deng1 ji1', '转机': '转~ 机', '安检': 'an1 jian3',
    '车速': 'che1 su4', '车位': '车 位', '电动车': 'dian4 dong4 che1',
    '出行': '出 行', '游玩': 'you2 wan2', '景区': 'jing3~ qu1',
    '美景': '没 井', '目的地': 'mu4 di4 di4', '假日': 'jia4 ri4',
    '节假日': 'jie2 jia4 ri4', '全球': 'quan2 qiu2', '各地': 'ge4 di4',
    '村': 'cun1', '度假': 'du4 jia4', '大赛': 'da4 sai4',
    '参赛': 'can1 sai4', '获奖': 'huo4 奖', '歌声': 'ge1 sheng1',
    '收听': 'shou1 ting1', '爱心': 'ai4~ xin1', '感人': 'gan3 ren2',
    '受不了': 'shou4~ bu4* liao3', '提出': 'ti2 chu1', '提到': 'ti2 dao4',
    '基本上': 'ji1 ben3 shang4', '实际上': 'shi2 ji4 shang4', '加快': 'jia1 kuai4',
    '加上': 'jia1 shang4', '低于': 'di1 yu2', '高于': 'gao1 yu2',
    '摄氏度': 'she4 世 du4', '留下': 'liu2~ xia4', '暂停': 'zan4 ting2',
    '远离': 'yuan3 li2', '起到': 'qi3 dao4', '分为': 'fen1 wei2',
    '多样': 'duo1~ yang4', '少见': '少 见', '不便': 'bu2 bian4',
    '年底': 'nian2 di3', '再次': 'zai4 ci4', '全身': 'quan2 shen1',
    '各个': 'ge4 ge4', '各位': 'ge4~ wei4', '父女': 'fu4 nv3',
    '父子': 'fu4 zi3', '母女': 'mu2 nv3', '母子': 'mu2~ zi3',
    '抬头': 'tai2 tou2', '底下': 'di3~ xia4*', '着火': 'zhao2 huo3',
    '干活': 'gan4 huo2', '上门': 'shang4 men2', '使': '史',
    '用来': 'yong4 lai2', '用于': 'yong4 yu2', '不光': 'bu4 guang1',
    '此次': 'ci3 ci4', '之间': 'zhi1 jian1', '能否': 'neng2 fou3',
    '现有': 'xian4 you3', '有着': 'you3~ zhe4*', '叫作': 'jiao4 zuo4',
    '好好': 'hao2 hao3', '差点': 'cha4 dian3',
    '错过': '错 过', '巧克力': 'qiao3 ke4 li4',
    '怎么办': '怎么 办', '的话': 'de4* hua4', '除了': 'chu2 le4*', '一块': 'yi2 kuai4',
    '女朋友': '女 朋友', '大学生': '大学 生', '中学生': '中学 生',
    # HSK 5, перша частина
    '急诊': 'ji2 zhen3', '救护车': 'jiu4 hu4 che1', '过敏': 'guo4 min3', '减肥': 'jian3 fei2',
    '阳台': '阳~ 台', '公寓': 'gong1 yu4', '装修': 'zhuang1 xiu1', '闹钟': 'nao4 zhong1',
    '拖鞋': 'tuo1 xie2', '火锅': 'huo3 guo1', '烧烤': 'shao1 kao3', '海鲜': 'hai3 xian1',
    '口味': 'kou3~ wei4', '分手': 'fen1~ shou3', '婚礼': '昏 礼', '老公': 'lao3 gong1',
    '子女': 'zi2 nv3', '外公': 'wai4 gong1', '恭喜': 'gong1 xi3', '陪伴': 'pei2 ban4',
    '相处': 'xiang1 chu3', '惊喜': 'jing1 xi3', '客户': 'ke4 hu4', '员工': 'yuan2 gong1',
    '团队': 'tuan2 dui4', '简历': 'jian3 li4', '网络': 'wang3 luo4', '下载': 'xia4~ zai4',
    '登录': 'deng1 lu4', '账户': 'zhang4 hu4', '删除': 'shan1 chu2', '屏幕': 'ping2 mu4',
    '鼠标': 'shu3 biao1', '充电': '冲 电', '机器人': 'ji1 qi4 ren2', '留言': 'liu2 yan2',
    '由此': 'you2 ci3',
    # HSK 5, друга частина
    '媒体': 'mei2~ ti3', '宠物': 'chong3 wu4', '角色': '绝~ 色', '驾照': 'jia4~ zhao4',
    '迷路': 'mi2 录', '站台': 'zhan4 tai2', '旅行社': 'lv3~ xing2 she4', '押金': 'ya1~ jin1',
    '报警': '报 井', '保安': 'bao3 an1', '实验': 'shi2 yan4', '实验室': 'shi2 yan4 shi4',
    '品牌': 'pin3~ pai2', '打包': 'da3 bao1', '盒饭': 'he2 fan4', '牛仔裤': 'niu2 zai3 ku4',
    '分享': 'fen1 xiang3', '完美': 'wan2 mei3', '魅力': 'mei4 li4',
    # HSK 5, третя частина
    '日历': 'ri4 利', '台灯': 'tai2 deng1', '吸管': '吸 guan3', '名片': 'ming2 pian4',
    '领带': 'ling3 dai4', '西装': '吸 zhuang1', '车库': 'che1 库', '书房': 'shu1 fang2',
    '住址': '住 zhi3', '物业': 'wu4 ye4', '家电': 'jia1 dian4', '二维码': 'er4 wei2 ma3',
    '便利店': 'bian4 li4 dian4', '酒吧': 'jiu3 ba1', '大象': 'da4 xiang4', '嘉宾': 'jia1 bin1',
    '志愿者': 'zhi4 yuan4 zhe3', '公务员': 'gong1~ wu4~ 原', '消费者': 'xiao1 fei4 zhe3', '飞行员': 'fei1 xing2 yuan2',
    '熟人': 'shu2 ren2', '姥爷': 'lao3 ye2*', '大爷': 'da4 ye2*', '大妈': 'da4 ma1',
    '休闲': 'xiu1~ 嫌', '近年来': 'jin4 nian2 lai2', '年初': 'nian2 chu1', '国庆': 'guo2 qing4',
    '熬夜': 'ao2 ye4', '时差': 'shi2 cha1', '过期': '过 七', '保质期': '保 志 qi1',
    '年夜饭': 'nian2 ye4 fan4', '压岁钱': 'ya1 sui4 qian2', '纪念日': 'ji4 nian4 ri4', '合影': 'he2 ying3',
    '亲朋好友': '亲 peng2 hao2 you3', '亲情': 'qin1~ 情', '歌词': 'ge1 ci2', '开幕式': '开 mu4 shi4',
    '夜市': 'ye4 世', '开业': '开 夜', '离职': '梨 zhi2', '商务': 'shang1 wu4',
    '销量': 'xiao1 liang4', '售价': 'shou4 jia4', '促销': 'cu4 xiao1', '折扣': 'zhe2 kou4',
    '问卷': '问 juan4', '中介': 'zhong1 jie4', '领取': '铃 qu3', '配送': 'pei4 song4',
    '影视': 'ying3 shi4', '动画': 'dong4 hua4', '纪录片': 'ji4 lu4 pian4', '收看': '收 kan4',
    '平台': 'ping2 tai2', '在线': 'zai4 xian4', '浏览': 'liu2 懒', '账号': '帐 hao4',
    '共享': 'gong4 xiang3', '互动': 'hu4 dong4', '电子版': 'dian4 zi2 ban3', '高科技': 'gao1 ke1 ji4',
    '图书': 'tu2 shu1', '读音': 'du2 因', '造成': 'zao4 cheng2', '唯一': 'wei2 yi1',
    '胆小': 'dan2 xiao3', '无奈': 'wu2 nai4', '五颜六色': 'wu3 严 liu4 se4', '灰色': 'hui1 se4',
    '好运': 'hao3 yun4', '刚好': '刚 hao3',
    # HSK 5, четверта частина
    '欧洲': 'ou1 zhou1', '行走': '刑 zou3', '超速': 'chao1 su4', '车祸': 'che1 huo4',
    '车主': 'che1 zhu3', '住宿': '住 su4', '低头': 'di1 tou2', '宽度': 'kuan1 du4',
    '小于': 'xiao3 yu2', '足够': 'zu2 gou4', '升温': 'sheng1 wen1', '音量': 'yin1 辆',
    '样式': 'yang4 shi4', '灯光': 'deng1 guang1', '全新': 'quan2 心', '二手': 'er4 手',
    '知名': 'zhi1 ming2', '疼痛': 'teng2 tong4', '缓解': 'huan2 jie3', '流感': 'liu2 gan3',
    '餐饮': 'can1 yin3', '美味': 'mei3 wei4', '酸甜苦辣': 'suan1 甜 ku3 la4', '汗水': 'han4 shui3',
    '学分': '学 fen1', '中级': 'zhong1 ji2', '研发': 'yan2 fa1', '调研': 'diao4 严',
    '心态': 'xin1~ tai4', '失恋': 'shi1~ 恋', '泪水': 'lei4 shui3', '社区': 'she4 qu1',
    '城区': 'cheng2 qu1', '中外': 'zhong1 wai4', '中华': 'zhong1 hua2', '工艺': 'gong1 yi4',
    '国画': 'guo2 hua4', '开通': '开 tong1', '拨打': '拨 da3', '占线': 'zhan4 xian4',
    '话费': 'hua4 fei4', '键': 'jian4', '从不': 'cong2 埠', '此前': 'ci3 qian2',
    # HSK 5, п’ята частина
    '一代': 'yi2 dai4', '一次性': 'yi2 ci4 xing4', '单一': 'dan1 yi1', '丰富多彩': 'feng1 fu4 duo1 cai3',
    '升级': 'sheng1 ji2', '签': 'qian1', '赠': 'zeng4', '扇': 'shan1',
    '最佳': 'zui4 jia1', '高效': 'gao1 xiao4', '电动': 'dian4 dong4', '总部': 'zong3 bu4',
    '在场': 'zai4 chang3', '提起': 'ti2 qi3', '约定': 'yue1~ ding4', '应对': 'ying4 dui4',
    '成年': 'cheng2 nian2', '纪录': 'ji4 lu4', '打断': 'da3 duan4', '有助于': 'you3 住 yu2',
    '展示': 'zhan3 shi4', '视为': 'shi4 wei2', '当作': 'dang4 zuo4', '当成': 'dang4 cheng2',
    '称为': 'cheng1~ wei2', '作出': 'zuo4 chu1', '好评': 'hao3 凭', '户外': 'hu4 wai4',
    '赛场': 'sai4~ chang3', '向上': 'xiang4 shang4', '面向': '面 向', '泪': 'lei4',
    '大事': 'da4 shi4', '原有': 'yuan2 you3', '特有': 'te4 you3', '无关': 'wu2 guan1',
    '适用': 'shi4 yong4', '总体': 'zong2 ti3', '及': 'ji2', '正如': 'zheng4 ru2',
    '凭借': 'ping2 jie4', '哈': 'ha1', '首次': 'shou3 ci4', '一路': 'yi2 lu4',
    '中期': 'zhong1 qi1', '近日': 'jin4 ri4', '前来': 'qian2 lai2', '在内': 'zai4 nei4',
    '本地': 'ben3 di4', '出自': 'chu1 zi4', '没法': 'mei2 fa3', '中华民族': 'zhong1 hua2 min2 zu2',
    '路人': 'lu4 ren2',
    # HSK 6, службові слова
    '好不容易': 'hao3 bu4 rong2 yi4', '也好': 'ye2 hao3', '为的是': 'wei4 de4* 室', '较为': '叫 wei2',
    '那倒是': '那 倒是', '放着': 'fang4~ zhe4*', '一不小心': 'yi2 bu4 xiao3 心',
}
LOW_FIRST = {'保', '表', '少', '早', '奶', '小', '走', '网', 'shou3', 'nv3', 'xiao3', '好', 'er3', 'qiao3', 'duan3', 'jie3',
              '五', '九', '打', '手', '女', 'zao3', 'hao3'}


def join_parts(names, words, syllables):
    """Слово з окремих записів: Kokoro псує тони окремих слів. Зірочка після
    назви: склад легкий, тобто короткий і тихий; «~»: не прискорювати."""
    parts = []
    for n, name in enumerate(names):
        light = name.endswith('*')
        c = name.rstrip('*~')
        a, rate = load(Path(words) / f'{c}.mp3' if is_han(c[0]) else
                       Path(syllables) / f'cmn-{c}.mp3')
        k = rate // 100
        e = np.sqrt(np.convolve(a ** 2, np.ones(k) / k, 'same'))
        on = np.where(e > e.max() * 0.03)[0]
        a = a[on[0]:on[-1]]
        if n + 1 < len(names):
            # Третій тон перед іншим складом низький, без підйому в кінці.
            if c in LOW_FIRST or c.endswith('3'):
                a = a[:int(len(a) * 0.62)]
            speed = 1.3 if len(c) == 1 or not is_han(c[0]) else 1.1
            if name.endswith('~'):
                speed = 1
        else:
            speed = 1.1
        a = np.frombuffer(subprocess.run(
            ['ffmpeg', '-v', 'error', '-f', 'f32le', '-ar', str(rate), '-ac', '1', '-i', '-',
             '-af', f'atempo={1.8 if light else speed}', '-f', 'f32le', '-'],
            input=a.astype('float32').tobytes(), capture_output=True, check=True).stdout, 'float32')
        fade = np.minimum(1, np.minimum(np.arange(len(a)), np.arange(len(a))[::-1]) / (2 * k))
        parts += [a * fade / np.sqrt(np.mean(a ** 2)) * (0.6 if light else 1), np.zeros(3 * k)]
    return np.concatenate(parts[:-1]) * 0.1, rate


def plan():
    """(файл, ієрогліфи, піньїнь, голос, вид)"""
    q = r"'((?:[^'\\]|\\.)*)'"
    s = r',\s*'
    words = (SRC / 'words.dart').read_text(encoding='utf8')
    jobs = []
    for m in re.finditer(rf'Word\(\s*{q}{s}{q}{s}{q}{s}{q}{s}{q}{s}{q}', words):
        i, zh, py, _, sz, sp = m.groups()
        jobs += [(f'w_{i}', zh, py, WOMAN, 'word'), (f's_{i}', sz, sp, WOMAN, 'text')]
    for m in re.finditer(rf'Say\(\s*{q}{s}{q}{s}{q}{s}{q}(\s*,\s*partner: true)?',
                         (SRC / 'phrases.dart').read_text(encoding='utf8')):
        jobs.append((f'p_{m[1]}', m[2], m[3], MAN if m[5] else WOMAN, 'text'))
    grammar = ''.join((SRC / f).read_text(encoding='utf8')
                      for f in ('grammar.dart', 'articles.dart'))
    for part in grammar.split('\n  Rule(\n')[1:]:
        rid = re.match(rf'\s*{q}', part)[1]
        for n, e in enumerate(re.finditer(rf'Example\(\s*{q}{s}{q}', part)):
            jobs.append((f'g_{rid}_{n}', e[1], e[2], WOMAN if n % 2 == 0 else MAN, 'text'))
    for p in dict.fromkeys(re.findall(r"LetterWord\(\s*'([^']+)'",
                                      (SRC / 'letters.dart').read_text(encoding='utf8'))):
        key = numbered(p).replace('ü', 'v')
        jobs.append((f'y_{key}', '', p, WOMAN, 'syllable'))
    return jobs


def main():
    a = argparse.ArgumentParser()
    a.add_argument('--kokoro', required=True)
    a.add_argument('--words', required=True)
    a.add_argument('--syllables', required=True)
    a = a.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    jobs = plan()
    vocab = {z for n, z, *_ in jobs if n.startswith('w_')} | {
        '乌克兰', '安娜', '王明', '两个', '什么', '我们', '他们', '你们'}
    todo = [j for j in jobs if not (OUT / f'{j[0]}.ogg').exists()]
    print(f'Усього {len(jobs)}, озвучити {len(todo)}')
    tts = None
    for name, zh, py, voice, kind in todo:
        native = (Path(a.words) / f'{zh}.mp3' if kind == 'word' else
                  Path(a.syllables) / f'cmn-{name[2:]}.mp3')
        if zh in AS_SYLLABLE and kind == 'word':
            native = Path(a.syllables) / f'cmn-{AS_SYLLABLE[zh]}.mp3'
        if kind != 'text' and native.exists():
            save(name, *load(native))
            continue
        number = len(zh) > 1 and not zh.strip('一二三四五六七八九十')
        if kind == 'word' and (number or zh in JOINED):
            names = list(zh) if number else JOINED[zh].split()
            save(name, *join_parts(names, a.words, a.syllables))
            continue
        if kind == 'word':
            print('Нема запису носія, озвучує Kokoro:', zh)
        tts = tts or Kokoro(a.kokoro)
        save(name, *tts.say(tts.text(zh, py, vocab), voice, 0.8 if kind == 'word' else 0.9))


if __name__ == '__main__':
    main()
