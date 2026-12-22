import SwiftUI
#if os(iOS)
import UserNotifications
#endif

enum Kind: String, Codable, CaseIterable, Identifiable {
    case people, things, wish, clips, places, pages, care, finance
    case chat, task, note, mail, gift, journal, memory, focus, birthday, expense, meet, location, boundary, application, measure, outfit, mood
    var id: String { rawValue }
    var icon: String {
        switch self {
        case .people,.things,.wish,.clips,.places,.pages,.care,.finance: areaSymbol
        case .chat: "bubble.left"
        case .task: "checkmark.circle"
        case .note: "square.and.pencil"
        case .mail: "envelope"
        case .gift: "gift"
        case .journal: "book"
        case .memory: "clock.arrow.circlepath"
        case .outfit: "tshirt"
        case .mood: "face.smiling"
        case .birthday: "birthday.cake"
        case .expense: "creditcard"
        case .meet: "bubble.left.and.bubble.right"
        case .location: "shippingbox"
        case .application: "paperplane"
        case .measure: "waveform.path.ecg"
        case .boundary: "bell"
        case .focus: "timer"
        }
    }
    func title(_ en: Bool) -> String {
        switch self {
        case .people,.things,.wish,.clips,.places,.pages,.care,.finance: areaTitle(en)
        case .chat: en ? "Chat" : "对话"
        case .task: en ? "Tasks" : "待办"
        case .note: en ? "Drawer" : "杂物间"
        case .mail: en ? "Mail" : "投递箱"
        case .gift: en ? "Gifts" : "礼物往来"
        case .journal: en ? "Journal" : "日记"
        case .memory: en ? "Memories" : "往事"
        case .mood: en ? "Mood":"心情"
        case .outfit: en ? "Outfits":"穿搭簿"
        case .birthday: en ? "Birthdays":"生日"
        case .expense: en ? "Spending":"花销"
        case .meet: en ? "Next time":"下次见"
        case .location: en ? "Where":"东西在哪"
        case .application: en ? "Applications":"申请追踪"
        case .measure: en ? "Metrics":"指标本"
        case .boundary: en ? "Rules":"规则"
        case .focus: en ? "Focus" : "专注"
        }
    }
}
struct Item: Identifiable, Codable, Equatable {
    var id = UUID()
    var kind: Kind
    var text: String
    var english: String? = nil
    var date = Date()
    var time = ""
    var mine = false
    var done = false
    var saved = false
    var hidden = false
    var byMail = false
    var link: UUID? = nil
    var person = ""
    var cents: Int? = nil
    var track:UUID?
    var category:String?
    var planned:Date?
    var unscheduled:Bool?
    var completed:Date?
    var effort:Int?
    var taskBudget:Int? // planned amount in cents, separate from ledger entries
    var special:String?
    var trackLabel:String?
    var replyTo:UUID?
    var publisher:String?
    var stage:Int?
    var measure:String?
    var reading:ReadingDetail?
    var unit:String?
    var reference:UUID?
    var temperature:Int?
    var cityName:String?
    var received:Bool?
    var file:Detail?
    var restricted:Bool?
    var weatherSource:Bool?
    var workspace:UUID?
    var answers:[UUID:String]?
    var paid:Int?
    var settled:Bool?
    var regimen:String?
    var due:Date?
    var renewal:Int?
    var tied:[UUID]?
    var ignoredMeetups:[UUID]?
    var privateNote:Bool?
    var receipt:ChatReceipt?
    var foldedStatus:Bool?
    var previewOrigin:UUID?
    var doorID:String?
    var handledBy:String?
    var report:AtlasPlan?
    var resultCount:Int?
    var breathing:BreathLog?
    var checkInMood:MoodLog?
    var review:WorkReview?
    var moneyMove:MoneyMove?
    var milestones:[Milestone]?
    var parts:[UUID]?
    var releasedAt:Date?
    var options:[OptionNotes]?
    var stockCount:Int?
    var inventoryEnabled:Bool?
    var stockEvents:[SupplyEvent]?
    var threshold:Int?
    func display(_ en: Bool) -> String { en ? english ?? text : text }
}
struct Session: Codable {
    var end: Date
    var length: Int
    var left: Int?
    var later: Bool
    var task: UUID?
}
struct Book: Codable {
    var en = false
    var name = ""
    var chapter = ""
    var about = ""
    var manual:GuideNotes?
    var cover = 0
    var canvas:CoverStyle?
    var photo: Data?
    var small = false
    var quiet = false
    var minutes = 5
    var session: Session?
    var checkIn = false
    var checkedTask: UUID?
    var entries = [Item]()
    var views = [Extraction]()
    var atlasBookmarks:[AtlasBookmark]?
    var stepIDs = [UUID: [String]]()
    var tracks:[Track]?
    var rules:[Boundary]?
    var voices:[String:Voice]?
    var mix:Mix?
    var favorites:[String]?
    var accounts:[String]?
    var shelved:[Item]?
    var dialogue:Dialogue?
    var city:City?
    var forecast:Weather?
    var cold:Bool?
    var modelOff:Bool?
    var cloudOptIn:Bool?
    var automaticFiling:Bool?
    var groupOrder:[Int]?
    var doorOrder:[Kind]?
    var shortcuts:[String:[String]]?
    var showPrivate:Bool?
    var showChat:Bool?
    var frequency:Int?
    var lastHello:Date?
    var library:KnowledgeBase?
    var readingTerms:[String:String]?
    var surfaced:[UUID]?
    var avoid:[String]?
    var snoozeUntil:Date?
    var studio:WorkspaceState?
    static func personal() -> Book {
        var b = Book()
        b.tracks = []
        b.rules = Boundary.defaults
        b.voices = ["master": Voice(followed: true)]
        b.studio = WorkspaceState()
        var open = Extraction(.task)
        open.status = 1
        open.seedName = 1
        b.views = [open]
        return b
    }
    static func sample() -> Book {
        var b = Book()
        let now = Date()
        func earlier(_ days: Int) -> Date {
            Calendar.current.date(byAdding: .day, value: -days, to: now) ?? now
        }
        b.entries = [
            Item(kind: .memory, text: "下一次下雨，去旧书店待一个下午。", english: "Next rainy day, spend the afternoon in a secondhand bookshop.", date: earlier(138)),
            Item(kind: .memory, text: "以后想有一张很大的书桌，靠着窗。", english: "Someday I want a really big desk by a window.", date: earlier(89)),
            Item(kind: .gift, text: "银色项链", english: "Silver necklace", date: earlier(67), person: "Lin", cents:38000),
            Item(kind: .gift, text: "手冲壶", english: "Coffee kettle", date: earlier(56), person: "Jo", cents:19900),
            Item(kind: .gift, text: "山茶花", english: "Camellias", date: earlier(42), person: "Lin", cents:6500),
            Item(kind: .gift, text: "电影票", english: "Cinema tickets", date: earlier(29), person: "Mia", cents:9200),
            Item(kind: .gift, text: "木质香水", english: "Cedar perfume", date: earlier(18), person: "Jo", cents:26000),
            Item(kind: .gift, text: "手写卡片", english: "Handmade card", date: earlier(12), person: "Mia"),
            Item(kind: .gift, text: "陶艺体验课", english: "Pottery class", date: earlier(5), person: "Lin", cents:16800),
            Item(kind: .note, text: "整理上个月那卷胶片", english: "Sort last month’s film scans", date: earlier(25)),
            Item(kind: .note, text: "去河边骑一圈车", english: "Bike along the river", date: earlier(10)),
            Item(kind: .journal, text: "今天走了一条没走过的路。发现一家小小的面包店。", english: "Took a different walk today. Found a tiny bakery.", date: earlier(4)),
            Item(kind: .task, text: "修改简历", english: "Edit résumé", time: "10:00"),
            Item(kind: .task, text: "给小林挑生日礼物", english: "Pick a gift for Lin", time: "17:00"),
            Item(kind: .task, text: "回复导师邮件", english: "Reply to advisor", time: "08:10", done: true),
            Item(kind: .chat, text: "下周小林生日，想带她去做陶艺。", english: "Maybe pottery for Lin’s birthday next week?",time: "08:10",mine:true),
            Item(kind: .chat, text: "你们上次聊过的那家？", english: "The place you two talked about?"),
            Item(kind: .chat, text: "对，就是那家。", english: "Yes, that one.", mine:true),
            Item(kind: .chat, text: "还有，昨天你让我盯着你改简历。", english: "Also, you asked me to keep you on track with your résumé.", time: "08:26"),
            Item(kind: .chat, text: "我说过吗？", english: "Did I?", mine: true),
            Item(kind: .chat, text: "原话是「再拖就管管我」。", english: "You said, “Don’t let me put it off again.”"),
            Item(kind: .chat, text: "好吧，十点叫我。", english: "Okay. Remind me at ten.", mine: true),
            Item(kind: .chat, text: "还有两分钟。打开了吗？", english: "Two minutes to go. Got it open?",time: "09:58"),
            Item(kind: .chat, text: "打开了，但今天有点没电。", english: "Yeah. I’m running on empty.",mine: true),
            Item(kind: .chat, text: "那就只改第一段。", english: "Just the first paragraph, then.")
        ]
        var open = Extraction(.task)
        open.status = 1
        open.seedName = 1
        var gifts = Extraction(.gift)
        gifts.person = "Lin"
        gifts.seedName = 2
        b.views = [open,gifts]
        #if PROTOTYPE
        b.studio=WorkspaceState()
        b.entries += [
            Item(kind:.note,text:"长日将尽",english:"The Remains of the Day",date:earlier(2),file:Detail(desk:"reading",marker:"92")),
            Item(kind:.note,text:"海街日记",english:"Our Little Sister",date:earlier(4),done:true,person:"阿宁",file:Detail(desk:"film",note:"还想再看一遍夏天的镰仓。"),review:WorkReview(by:"是枝裕和   2015",status:2,stars:4)),
            Item(kind:.finance,text:"音乐会员",english:"Music",date:earlier(18),cents:1800,file:Detail(desk:"subscription"),due:earlier(-1),renewal:1),
            Item(kind:.finance,text:"餐饮",english:"Dining",date:now,cents:140000,file:Detail(desk:"budget")),
            Item(kind:.expense,text:"晚饭",english:"Dinner",date:now,person:"阿宁",cents:8400,file:Detail(desk:"expense",tag:"餐饮"),paid:16800,settled:false),
            Item(kind:.things,text:"深灰大衣",english:"Grey coat",date:earlier(5),file:Detail(desk:"closet",wears:[earlier(3)])),
            Item(kind:.location,text:"护照",english:"Passport",date:earlier(6),person:"书桌第二格"),
            Item(kind:.care,text:"散步",english:"Walk",date:earlier(2),file:Detail(desk:"activity"))
        ]
        b.entries += portalExamples(now)
        let samplePeople=[("Lin",0),("阿宁",1),("Jo",1),("Mia",2)]
        for (name,level) in samplePeople {
            b.entries.append(Item(kind:.people,text:name,date:earlier(41),person:name,file:Detail(desk:"profile",closeness:level)))
        }
        b.entries.append(Item(kind:.people,text:"Lin ↔ Jo",date:earlier(32),person:"Lin",file:Detail(desk:"edge",peer:"Jo")))
        b.entries.append(Item(kind:.people,text:"旧书店",english:"Bookshop",date:earlier(18),person:"阿宁",stage:2,file:Detail(desk:"visit",topic:"借给她的相机用得还习惯吗")))
        b.entries.append(Item(kind:.people,text:"喝咖啡",english:"Coffee",date:earlier(-2),person:"阿宁",stage:1,file:Detail(desk:"visit",topic:"问她后来有没有去京都")))
        b.entries.append(Item(kind:.people,text:"喜欢拍胶片的朋友",english:"A film photographer",date:earlier(6),person:"小夏",stage:0,file:Detail(desk:"visit",intro:true)))
        b.entries.append(Item(kind:.gift,text:"手作陶杯",english:"Ceramic cup",date:earlier(3),person:"Lin",received:true))
        b.entries.append(Item(kind:.birthday,text:"Lin",planned:Calendar.current.date(from:DateComponents(year:2000,month:3,day:17))))
        b.entries.append(Item(kind:.wish,text:"学做一只杯子",english:"Make my own cup",date:earlier(23),file:Detail(desk:"learn")))
        #endif
        
        return b
    }
}

@MainActor final class Store: ObservableObject {
    @Published var book: Book { didSet { save();scheduleKnowledge() } }
    @Published var eraseReport:String?
    @Published var knowledgeBusy=false
    @Published var knowledgeMessage=""
    var knowledgeClient:any KnowledgeService=PublicSearch()
    var knowledgeDelay:Task<Void,Never>?
    var knowledgeJob:Task<Void,Never>?
    var knowledgeToken:UUID?
    var knowledgeActive=false
    @Published var tab = 0
    @Published var feedMode=0
    var readingPosition=[Int:UUID]()
    @Published var selected: UUID?
    @Published var arriving:UUID?
    // Streaming updates belong to the single pending bubble, not Dashboard.
    let replyDraft=ChatDraft()
    var fragment:String {
        get{replyDraft.text}
        set{if replyDraft.text != newValue {replyDraft.text=newValue}}
    }
    @Published var waitingFor:UUID?
    @Published var clip=""
    @Published var focusDate=dayStart(Date())
    @Published var atlasMode=0
    @Published var atlasSearch=""
    @Published var atlasConversation=AtlasConversation()
    var atlasThinking:Task<Void,Never>?
    @Published var catalogSearch=""
    @Published var catalogFolded=Set<Int>()
    @Published var atlasScope=AtlasScope()
    @Published var atlasFilterOpen=false
    @Published var atlasKind=""
    @Published var feedSearching=false
    @Published var feedQuery=""
    @Published var density=0
    @Published var topSignal=0
    @Published var carry:UUID?
    @Published var skipSyntax=false
    @Published var toastText=""
    var undoSaved:Item?
    var toastTask:Task<Void,Never>?
    let dragKey="life-"+UUID().uuidString+"/"
    var familySelection=[String:Int]()
    var metricRequest:Int?
    var ledgerInput=CashDraft()
    var mediaFocus=[String:UUID]()
    var chosenFriend:String?
    var quickSource:String?
    var chatFormOrigin:UUID?
    var freshReceipt:UUID?
    @Published var fetchingReport:UUID?
    var reportJob:Task<Void,Never>?
    var selectedStock:UUID?
    var medicineSource:UUID?
    var readingIntent:Task<Void,Never>?
    var seedPrice=""
    var seedTime=""
    var composeSeed=""
    var cityDraft=""
    var provider:any MasterProvider=DeepSeek()
    var completingWith:String?
    var cloudContext=MasterContext()
    var generation:Task<Void,Never>?
    var replyDeadline:Task<Void,Never>?
    var modelRestUntil=Date.distantPast
    var waitingModelID:UUID?
    var reminderTask:Task<Void,Never>?
    @Published var panel: Panel? {didSet{if panel == nil {history=[]}}}
    @Published var error: String?
    @Published var editKind: Kind = .chat
    @Published var table: Extraction?
    let chatDraft=ChatDraft()
    var composer:String {
        get {chatDraft.text}
        set {chatDraft.text=newValue}
    }
    @Published var now=Date()
    @Published var composeTrack:UUID?
    @Published var planDate=Date()
    @Published var scope=0
    @Published var byCategory=false
    @Published var history=[Panel]()
    func push(_ target:Panel) {
        if target == panel {return};if let p=panel {history.append(p)}
        panel=target
    }
    func back() {let next=history.popLast();panel=next}
    let url: URL?
    let personal: Bool
    private(set) var inUse = true
    @Published private(set) var storageFailed = false
    init(demo: Bool = false, testFolder: URL? = nil, personal: Bool = false) {
        self.personal = personal
        var book = personal ? Book.personal() : Book.sample()
        var url: URL?
        var failure: String?
        if !demo {
            do {
                let base = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
                #if PROTOTYPE
                let root = testFolder ?? base.appendingPathComponent("LifeStudio05", isDirectory: true)
                #else
                let root = testFolder ?? base.appendingPathComponent("LifeLocalPreview", isDirectory: true)
                #endif
                let folder = personal ? root.appendingPathComponent("Personal", isDirectory: true) : root
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                let old = folder.appendingPathComponent("preview-v1.json")
                let previous = folder.appendingPathComponent("preview-v2.json")
                let target = folder.appendingPathComponent("preview-v3.json")
                if FileManager.default.fileExists(atPath: target.path) {
                    book = try JSONDecoder().decode(Book.self, from: Data(contentsOf: target))
                } else if FileManager.default.fileExists(atPath:previous.path) {
                    book = try JSONDecoder().decode(Book.self,from:Data(contentsOf:previous))
                } else if FileManager.default.fileExists(atPath:old.path) {
                    book = try JSONDecoder().decode(Book.self,from:Data(contentsOf:old))
                }
                url = target
            } catch { failure = error.localizedDescription }
        }
        book.prepare()
        self.url = url
        self.book = book
        self.now=Date()
        self.error = failure
        storageFailed = failure != nil
        guard !storageFailed else { return }
        refreshDigest()
        renewRules()
        if let session = book.session, session.left == nil, session.end > Date() { schedule(session) }
    }
    func leaveSpace() {
        guard inUse else{return}
        cancelLookup()
        knowledgeActive=false
        stopKnowledge()
        readingIntent?.cancel()
        inUse = false
        cloudContext=MasterContext()
        clearGeneration()
        atlasThinking?.cancel()
        toastTask?.cancel()
        unschedule()
        #if os(iOS)
        reminderTask?.cancel()
        clearRuleAlerts()
        #endif
    }
    private func save() {
        guard let url, inUse, !storageFailed else { return }
        do {
            let data = try JSONEncoder().encode(book)
            #if os(iOS)
            try data.write(to: url, options: [.atomic, .completeFileProtection])
            #else
            try data.write(to: url, options: .atomic)
            #endif
        } catch {
            storageFailed = true
            self.error = error.localizedDescription
        }
    }
    var en: Bool { book.en }
    func tr(_ cn: String, _ en: String) -> String { self.en ? en : cn }
    var tasks: [Item] { book.entries.filter { $0.kind == .task } }
    var open: [Item] { today.filter { !$0.done } }
    var current: Item? { open.first { $0.id == selected } ?? open.first }
    func item(_ id: UUID?) -> Item? {
        guard let id else{return nil}
        return book.entries.first{$0.id==id}
    }
    func update(_ id: UUID, _ change: (inout Item) -> Void) {
        if let index = book.entries.firstIndex(where: { $0.id == id }) { change(&book.entries[index]) }
    }
    func toggle(_ id: UUID) {
        update(id) { $0.done.toggle();$0.completed=$0.done ? now:nil }
        if book.checkedTask==id {book.checkIn=false}
        if book.session?.task == id { cancel() }
        if selected == id { selected = nil }
    }
    func reply(_ text: String, _ english: String) {
        book.entries.append(Item(kind: .chat, text: text, english: english))
    }
    func add(_ entry: Item) {
        var row = entry
        if row.kind != .boundary, let source = item(row.link), !allowsSources(source, { !$0.confidential }) {
            row.restricted = true
        }
        book.entries.append(row)
        if entry.kind == .task { selected = entry.id }
    }
    func derive(_ source: Item, kind: Kind = .task) {
        if let old = book.entries.first(where: { $0.kind == kind && $0.link == source.id }) {
            panel = .task(old.id)
        } else {
            var new = Item(kind: kind, text: source.text, english: source.english, link: source.id)
            new.mine = true;new.track=active(source.track) ? source.track:nil
            add(new)
            if source.kind == .chat && !storageFailed {
                var b=book
                attachReceipt(in:&b,origin:source.id,targets:[new.id])
                book=b
            }
        }
    }
    func start(minutes: Int, later: Bool = false) {
        guard book.session == nil else { return }
        let s = Session(end: Date().addingTimeInterval(Double(minutes*60)), length: minutes*60, later: later, task: current?.id)
        book.checkIn = false
        book.session = s
        schedule(s)
    }
    func pause() {
        guard var s = book.session else { return }
        if let left = s.left {
            s.end = Date().addingTimeInterval(Double(left))
            s.left = nil
            book.session = s
            schedule(s)
        } else {
            s.left = max(1,Int(ceil(s.end.timeIntervalSinceNow)))
            book.session = s
            unschedule()
        }
    }
    func tick() {
        guard inUse, !storageFailed else { return }
        let t=Date(),changed = !sameDay(now,t)
        let snoozeEnded=book.rules?.contains{rule in
            guard let edge=rule.later else{return false}
            return edge>now && edge<=t
        } ?? false
        if changed || snoozeEnded || Int(t.timeIntervalSince1970/60) != Int(now.timeIntervalSince1970/60) {
            if changed && sameDay(planDate,now) {planDate=t}
            now=t
            if changed {
                selected=nil;refreshDigest()
                renewRules()
            }
        }
        guard let s = book.session, s.left == nil, s.end <= Date() else { return }
        selected = s.task
        book.session = nil
        if s.later { reply("现在开始吗？","Ready now?") }
        else {
            book.checkIn = true
            book.checkedTask = s.task
            let name = item(s.task)?.display(en) ?? tr("这次专注","Focus")
            add(Item(kind: .focus, text: name, time: String(s.length / 60) + " min", link: s.task,track:item(s.task)?.track))
            reply("进展怎么样？","How far did you get?")
        }
    }
    func cancel() { book.session = nil; unschedule() }
    private func unschedule() {
        #if os(iOS)
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["focus"])
        #endif
    }
    private func schedule(_ session: Session) {
        guard inUse else { return }
        #if os(iOS)
        Task {
            let center = UNUserNotificationCenter.current()
            do {
                let allowed = try await center.requestAuthorization(options: [.alert,.sound])
                guard inUse, book.session?.end == session.end, book.session?.left == nil else { return }
                guard allowed else { error = tr("仅应用内提醒","In-app reminders only");return }
                let content = UNMutableNotificationContent()
                content.title = "Master"
                content.body = tr("时间到了。","Time’s up.")
                content.sound = .default
                let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1,session.end.timeIntervalSinceNow), repeats:false)
                try await center.add(UNNotificationRequest(identifier:"focus", content:content, trigger:trigger))
            } catch { self.error = error.localizedDescription }
        }
        #endif
    }
}
enum Panel: Equatable {
    case knowledge,erase
    case screen(Destination)
    case appointment(UUID?,String,VisitState),personAction(String,String)
    case section(Kind), desk(String), entry(String,UUID?,String?), person(String), layout(Kind?), viewer(UUID)
    case capture, local, city, wall(String), replyTo(UUID), account, tracks, track(UUID?), rules, rule(UUID?), quick, reset, batch, mix, voice(String), post(UUID), plan(UUID?,String?,Date?,UUID?)
    case task(UUID), list(Kind), mail(Kind), cover, settings, split(UUID), snooze, pick, profile, write(Kind, UUID?)
}
