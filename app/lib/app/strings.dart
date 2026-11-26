import '../core/creatures.dart';

/// Text shown to parents (Traditional Chinese). Children's screens use
/// pictures and voice; these strings are their accessibility labels and the
/// words a character "says".
abstract final class Strings {
  static const appName = '畫畫小鎮';

  // Town map (home).
  static String townOf(String name) => '$name的小鎮';

  // The welcome screen (first launch): name the town, pick a buddy.
  static const welcome = '歡迎來到畫畫小鎮！';
  static const welcomeHint = '幫你的小鎮取個名字，再選一個好朋友。';
  static const townName = '小鎮的名字';
  static const townSuffix = '的小鎮';
  static const pickBuddy = '選一個好朋友';
  static const letsGo = '出發！';
  static String buddySays(String buddy) => '我是$buddy，一起來蓋小鎮吧！';
  static const editTown = '改名字和好朋友';
  static String postcardsSent(int n) => '已經寄了 $n 張明信片';
  static const takePhoto = '拍照畫畫';
  static const album = '明信片冊';
  static const blankPaper = '白紙畫畫';
  static const switchChild = '切換小朋友';
  static const emptyTown = '小鎮還空空的，\n去拍照把它蓋起來吧！';
  static const emptyLot = '去拍照，寄到這裡就會蓋好喔！';
  static const bedtime = '天黑了，小鎮要睡覺囉。\n畫完這張就說晚安吧！';
  static String festivalLetter(String festival) => '$festival到了！\n咕咕送來一張著色畫';
  static String openLetter(String festival) => '打開$festival的信';
  static String pinLabel(String place, int n) => '$place的明信片，$n 張';
  static String townFolk(String place) => '你在$place畫的畫';

  /// What a screen reader calls the things on the islands you can poke (0.18, 2.0).
  static String toy(String kind) => switch (kind) {
        'train' => '捷運',
        'duck' => '鴨子',
        'boat' => '帆船',
        'balloon' => '熱氣球',
        'tower' => '台北101',
        'cloud' => '雲',
        _ => '汽車',
      };
  static String postcardsHere(int n) => '$n 張明信片';
  static String latest(String date) => '最近 $date';
  static const drawHere = '在這裡再畫一張';
  static String goTo(String place) => '去$place';
  static const places = '去哪裡玩';
  static const wherePlay = '要去哪裡玩呢？';
  static String enter(String place) => '進去$place';

  // The places you can go into: the zoo, the aquarium, the dinosaur park,
  // the transport museum, the botanical garden, the insect museum. The
  // words follow who lives there ([Residents]).
  static String sceneEmpty(String place, {Residents residents = Residents.animals}) =>
      '選一${residents.counter}來畫，\n畫好${residents.pronoun}就會${residents.verb}$place喔！';
  static String movedIn(String creature, String place, {Residents residents = Residents.animals}) =>
      '$creature${residents.verb}$place了！';
  static String drawNew(String place, {Residents residents = Residents.animals}) =>
      '畫一${residents.counter}新的，${residents.verb}$place';
  static String drawCreature(String creature) => '畫$creature';
  static String resident(String creature) => '你畫的$creature';
  static String feed(String food) => '餵大家吃$food';
  static String coins(int n) => '賣東西賺到的金幣，$n 個';
  static const customer = '來買東西的客人';
  static String backTo(String place) => '回到$place';
  static String postcardsAt(String place, int n) => '寄到$place的明信片，$n 張';
  static const close = '關閉';

  // Taking or picking a photo.
  static const camera = '用相機拍';
  static const photoLibrary = '從相簿選';
  static const captureHint = '對準你想畫的東西';
  static const cameraUnavailable = '相機打不開，請找爸爸媽媽幫忙';

  /// A drawing made on real paper, photographed into the town (0.18).
  static const paperPhoto = '拍我畫在紙上的畫';
  static const paperNotFound = '看不清楚你畫的畫，再拍一次好嗎？';
  static const backToMap = '回到地圖';

  // Turning the photo into a page.
  static const magic = '變變變！';
  static String magicHint(String name) => '$name正在把照片變成著色畫';
  static const whichOne = '你喜歡哪一張？';
  static const retake = '重拍';
  static const realistic = '真實風格';
  static const cute = '可愛風格';
  static const convertFailed = '這張照片轉不出來，換一張試試看';

  // Coloring.
  static const undo = '復原';
  // Parent mode (2.2): the town's day, and the background sound.
  static const dayCycle = '白天和晚上';
  static const dayCycleHint = '縮時：玩一下就看到天黑、天亮。不管選哪一個，真的到了晚上，咕咕都會提醒該睡覺了。';
  static String dayCycleName(String cycle) => switch (cycle) {
        'real' => '跟著真正的時間',
        'lapse' => '縮時：一天 10 分鐘',
        _ => '很快：一天 3 分鐘',
      };
  static const background = '背景音';
  static const backgroundHint = '「跟著地方」是小鎮的鳥叫、海洋館的泡泡、太空的聲音這些；選別的，每個地方都放同一種。';
  static String backgroundName(String background) => switch (background) {
        'auto' => '跟著地方',
        'musicBox' => '音樂盒',
        'xylophone' => '木琴',
        'waves' => '海浪',
        'birds' => '鳥叫',
        'rain' => '下雨',
        _ => '安靜',
      };
  static const zoomIn = '放大鏡';
  static const zoomOut = '看整張';
  static const zoomHint = '點一下想放大的地方';
  static const bucket = '油漆桶';
  static const crayon = '魔法畫筆';
  // The kinds of pen under 魔法畫筆.
  static const penCrayon = '蠟筆';
  static const penThick = '粗粗筆';
  static const penDots = '點點筆';
  static const penSpray = '噴漆';
  static const penWatercolor = '水彩筆';
  static const penNeon = '霓虹筆';
  static const penStripes = '條紋筆';
  static const paperColor = '換紙的顏色';
  static const rainbow = '彩虹筆';
  static const glitter = '亮晶晶筆';
  static const stamp = '印章';
  static const eraser = '橡皮擦';
  static String stampOf(String shape) => '$shape印章';
  static const pictureStamp = '用你畫的畫當印章';
  static const done = '畫好了，寄出';
  static const saveFailed = '存不起來，等一下再試一次';
  static String colorName(String c) => '$c色';

  // Sending.
  static const whereTo = '要寄到哪裡呢？';
  static const lastTime = '上次';
  static const morePlaces = '更多地方';
  static String sendTo(String place) => '寄到$place';
  static const sentStamp = '寄出';
  static const sent = '寄出囉！';
  static String newPlace(String place) => '新地方：$place！';
  static const backToTown = '回到小鎮';
  static const drawAgain = '再畫一張';

  // Album.
  static const all = '全部';
  static const favorites = '最愛';
  static const favorite = '我的最愛';
  static const drafts = '還沒寄出';
  static const emptyAlbum = '還沒有明信片，去拍照畫一張吧！';
  static String count(int n) => '$n 張';
  static const byTime = '依時間看';
  static const byPlace = '依地點看';
  static const newestFirst = '新到舊';
  static const oldestFirst = '舊到新';
  static const timelineRail = '時間軸，上下拖動';
  static const replay = '看畫畫的過程';
  static const watchAgain = '再看一次';
  static const backToAlbum = '回到明信片冊';
  static String dayLabel(DateTime day, DateTime now) =>
      '${day.year == now.year ? '' : '${day.year}年'}${day.month}月${day.day}日 星期${'一二三四五六日'[day.weekday - 1]}';
  static String monthShort(DateTime m) => '${m.month}月';
  static String monthLong(DateTime m) => '${m.year}年${m.month}月';

  // Parent gate.
  static const parentGateTitle = '家長確認';
  static const callParent = '請找爸爸或媽媽來喔';
  static String gateQuestion(String a, String b) => '「$a」加「$b」等於多少？';
  static const gateRules = '題目每次都不一樣。答錯 3 次要等 1 分鐘，再答錯會等更久。';
  static String gateWait(Duration d) =>
      d.inSeconds >= 60 ? '答錯太多次了，請等 ${(d.inSeconds / 60).ceil()} 分鐘' : '答錯太多次了，請等 ${d.inSeconds + 1} 秒';
  static const wrongAnswer = '答案不對，換一題';
  static const backspace = '刪除';

  // Parent mode.
  static const parentMode = '家長模式';
  static const children = '小朋友';
  static const addChild = '新增小朋友';
  static const dailyLimit = '每天可以玩多久';
  static String minutes(int m) => '$m 分';
  static const noLimit = '不限';
  static const dailyLimitHint = '快到時間時鴿子會先提醒；時間到了，會等孩子畫完手上這張再休息。';

  // Time to rest.
  static const almostRest = '再畫一下下，就要休息囉！';
  static const restWhenDone = '時間到囉！畫完這張，我們就休息。';
  static String restTitle(int finished) => finished == 0 ? '今天玩得好開心！' : '今天畫了 $finished 張，好棒！';
  static const restBody = '眼睛和小手要休息囉，\n明天再來畫畫吧！';
  static const restForParents = '家長：讓孩子再玩一下';
  static const tenMoreMinutes = '再玩 10 分鐘';
  static const noLimitToday = '今天不限時間';
  static const ourPlaces = '我們的地方';
  static const ourPlacesHint = '不使用定位，小朋友寄出明信片時自己選地方。點一下可以取名字。';
  static const placeName = '幫這個地方取名字';
  static const placeNameHint = '例如：大安森林公園';
  static const save = '儲存';
  static const cancel = '取消';
  static const other = '其他';
  static const voices = '聲音';
  static const creatureVoices = '角色說話的聲音';
  static const creatureVoicesHint = '動物園、海洋館、恐龍樂園裡的角色說話時，用手機內建的語音念出來。';
  static const soundEffects = '音效和背景聲音';
  static const soundEffectsHint = '塗顏色、點角色時的小聲音，還有每個地方的背景聲（鳥叫、下雨、海底泡泡）。大小跟著手機的媒體音量。';
  static const keepArt = '留住作品';
  static const keepArtHint = '作品只存在這支手機裡，沒有帳號可以備份。存到相簿，換手機也不會不見。';
  static String saveToAlbum(int n) => n == 0 ? '存到相簿（沒有新作品）' : '存到相簿（$n 張新作品）';
  static const shareArt = '分享作品';
  static const shareArtRow = '分享作品（LINE、IG⋯）';
  static const pickToShare = '選一張要分享的明信片。分享出去的是一張新做的圖卡：沒有原本的照片，也沒有小朋友的名字。';
  static const nothingToShare = '還沒有寄出的明信片。';
  static const sharedPlaceTitle = '圖卡上的地點';
  static const sharedPlaceKind = '只寫種類';
  static const sharedPlaceName = '寫地點名字';
  static const sharedPlaceNone = '不寫';
  static const shareHint = '按「分享」會打開手機的分享選單，可以傳到 LINE、IG，或存起來。APP 不會自己傳到任何地方。';
  static const shareNow = '分享';
  static const shareFailed = '分享不了，等一下再試一次';
  static const shareLineCreature = '謝謝你把我畫得這麼漂亮！';
  static const shareLineMine = '這是我畫的喔！';
  static String sentTo(String place) => '寄到$place';

  // Printing coloring pages (0.18).
  static const printRow = '印著色畫（A4）';
  static const printTitle = '印著色畫';
  static const printHint = '選幾張（最多 12 張），按「列印」會打開手機的列印選單：用連著的印表機印出來，或存成 PDF。';
  static const printOwn = '用照片做的';
  static const printFestivals = '節日';
  static const printName = '畫畫小鎮著色畫';
  static String printNow(int n) => n == 0 ? '列印' : '列印（$n 張）';
  static const printFailed = '印不出來，等一下再試一次';

  // The back of a postcard (0.18).
  static const notes = '明信片背面';
  static const notesRow = '幫孩子寫明信片背面';
  static const pickToWrite = '選一張明信片，把孩子說的話寫在背面。孩子在明信片冊點播放鍵看重播時，可以翻過來聽。';
  static const noteHint = '例如：這是我跟阿嬤在公園看到的鴨子';
  static const saveNote = '寫好了';
  static const noteSaved = '寫在背面了';
  static const hasNote = '背面有字';
  static const flip = '翻到背面';
  static const flipBack = '翻回正面';
  static String savedToAlbum(int n) => n == 0 ? '沒有新作品要存' : '已存 $n 張到相簿';
  static const albumNotAllowed = '沒有權限存到相簿，請到手機的設定打開';
  static const savingToAlbum = '存到相簿中…';
  static const albumFailed = '有些作品沒存進去，請再試一次';
  static const privacy = '隱私與安全';
  static const licenses = '開放原始碼授權';
  static String version(String v) => '版本 $v';

  // Privacy page.
  static const allOnPhone = '所有資料都在這支手機';
  static const allOnPhoneBody = '照片、畫、名字都不會離開手機。\n刪掉 APP 就全部刪除。';
  static const noUpload = '不上傳';
  static const noAds = '沒廣告';
  static const noChat = '沒聊天';
  static const noLocation = '不定位';
  static const permissions = 'APP 用到的權限';
  static const permCamera = '相機';
  static const permCameraUse = '按拍照時才用';
  static const permPhotos = '相片';
  static const permPhotosUse = '只讀你選的那張；家長按了才存進相簿';
  static const permLocation = '位置';
  static const permMicrophone = '麥克風';
  static const permNetwork = '網路';
  static const notUsed = '不使用';
  static const deleteSome = '刪掉一張畫或一位小朋友';
  static const deleteSomeTitle = '刪掉畫或小朋友';
  static const deleteSomeHint = '點一張畫，可以把它連同做它的照片一起刪掉。刪掉的找不回來。';
  static const noPictures = '還沒有畫。';
  static const deletePicture = '刪掉這張畫';
  static const deletePictureConfirm = '這張畫和做它的照片都會刪除，而且無法復原。確定要刪除嗎？';
  static const deletedPicture = '已刪掉這張畫';
  static const deleteChild = '刪掉這位小朋友';
  static String deleteChildConfirm(String town) => '「$town」裡所有的畫、照片和地點都會刪除，而且無法復原。確定要刪除嗎？';
  static const deletedChild = '已刪掉這位小朋友';
  static const deleteAll = '刪除所有資料';
  static const deleteAllConfirm = '所有作品和小朋友資料都會刪除，而且無法復原。確定要刪除嗎？';
  static const delete = '刪除';
  static const deleted = '已刪除所有資料';
}
