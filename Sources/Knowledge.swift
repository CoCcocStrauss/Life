import Foundation

enum SearchChannel:String,Codable,CaseIterable,Sendable {
    case off, papers, web
    func label(_ en:Bool)->String {
        switch self {
        case .off:return en ? "Off":"关闭"
        case .papers:return en ? "Crossref":"Crossref 文献"
        case .web:return en ? "Tavily":"Tavily 网页"
        }
    }
}
struct KnowledgeSource:Codable,Equatable,Sendable,Identifiable {
    let title:String
    let url:URL
    let excerpt:String
    var publication:String?
    var id:String {url.absoluteString}
    init?(_ title:String?,_ address:String?,_ summary:String?=nil) {
        guard let address,let url=URL(string:address),url.scheme?.lowercased()=="https",
              let host=url.host,host.contains("."),url.user==nil,url.password==nil,
              let label=title?.dropPattern("<[^>]*>").clean,!label.isEmpty else{return nil}
        self.title=label.brief(150);self.url=url
        excerpt=summary?.dropPattern("<[^>]*>").brief(260) ?? ""
    }
}
struct KnowledgePage:Codable,Equatable,Sendable,Identifiable {
    var id:String
    var term:String
    var channel:SearchChannel
    var date:Date
    var sources:[KnowledgeSource]
    var previousDate:Date?
    var newSources:Int?
}
struct KnowledgeBase:Codable,Equatable {
    var mode=SearchChannel.off
    var automatic=false
    var share=false
    var subscriptions=[String]()
    var blocked=[String]()
    var pages=[KnowledgePage]()
    var lastTry:Date?
}

struct PublicTopic:Identifiable,Equatable,Sendable {
    let id:String
    let cn:String
    let en:String
    let aliases:[String]
    var custom:Bool {id.hasPrefix("custom-")}
    init(_ cn:String,_ en:String,_ alternatives:[String]=[],custom:Bool=false) {
        id=custom ? "custom-"+cn.folded:en
        self.cn=cn;self.en=en
        aliases=([cn,en]+alternatives).map(\.folded)
    }
    func label(_ english:Bool)->String {english ? en:cn}
    func matches(_ lower:String)->Bool {aliases.contains(where:lower.contains)}
    static let catalog:[PublicTopic]=[
        .init("摄影","Photography",["拍照","胶片","相机","photo walk"]),
        .init("陶艺","Ceramics",["陶瓷","拉坯","pottery"]),
        .init("装帧","Bookbinding",["装订","手工书"]),
        .init("水彩","Watercolor",["watercolour"]),.init("版画","Printmaking",["木刻"]),
        .init("绘画","Drawing",["画画","素描","速写","sketching"]),
        .init("建筑","Architecture"),.init("室内设计","Interior design",["家装","装修","家居"]),
        .init("平面设计","Graphic design",["字体设计","排版"]),
        .init("穿搭","Fashion design",["穿搭","搭配衣服","服装设计","outfit"]),
        .init("化妆","Cosmetics",["美妆","彩妆","makeup"]),
        .init("香水","Perfume",["香氛","fragrance"]),
        .init("烘焙","Baking",["面包","bread making"]),.init("咖啡","Coffee",["手冲","espresso"]),
        .init("烹饪","Cooking",["菜谱","食谱","recipe"]),.init("园艺","Gardening",["盆栽","种花"]),
        .init("电影","Cinema",["影评","film studies","movie"]),.init("爵士乐","Jazz",["爵士"]),
        .init("钢琴","Piano"),.init("吉他","Guitar"),.init("古典音乐","Classical music"),
        .init("文学","Literature",["小说","诗歌","poetry","novel"]),.init("博物馆","Museums",["看展","museum"]),
        .init("骑行","Cycling",["骑车","自行车","bicycle"]),.init("攀岩","Rock climbing"),
        .init("徒步","Hiking",["爬山","登山","trekking"]),.init("游泳","Swimming"),
        .init("观鸟","Birdwatching"),.init("露营","Camping"),
        .init("旅行","Tourism",["旅行","旅游","travel"]),
        .init("外语学习","Language learning",["学英语","学法语","学日语","背单词"]),
        .init("编程","Computer programming",["编程","programming","coding"]),
        .init("机器学习","Machine learning"),.init("用户体验","User experience",["交互设计"]),
        .init("天文","Astronomy",["观星"]),.init("考古","Archaeology")
    ]
    static func named(_ term:String)->PublicTopic {
        catalog.first{$0.aliases.contains(term.folded)} ?? PublicTopic(term,term,custom:true)
    }
}
struct KnowledgeInterest:Identifiable {
    let topic:PublicTopic
    var items:[Item]
    var pinned:Bool
    var id:String {topic.id}
    var localOnly:Bool {topic.custom && !pinned}
}

protocol KnowledgeService:Sendable {
    func search(_ query:String,mode:SearchChannel,personal:Bool)async throws->[KnowledgeSource]
}
private final class SearchDelegate:NSObject,URLSessionTaskDelegate {
    func urlSession(_ session:URLSession,task:URLSessionTask,willPerformHTTPRedirection response:HTTPURLResponse,newRequest request:URLRequest,completionHandler:@escaping(URLRequest?)->Void){completionHandler(nil)}
}
struct PublicSearch:KnowledgeService {
    enum Failure:Error {case disabled,invalid,missingKey,empty}
    static let session:URLSession={
        let c=URLSessionConfiguration.ephemeral
        c.urlCache=nil;c.httpCookieStorage=nil;c.urlCredentialStorage=nil
        c.timeoutIntervalForRequest=12;c.timeoutIntervalForResource=20
        return URLSession(configuration:c,delegate:SearchDelegate(),delegateQueue:nil)
    }()
    static func request(_ query:String,mode:SearchChannel,key:String?=nil)throws->URLRequest {
        guard !query.clean.isEmpty,query.count<=48 else{throw Failure.invalid}
        var req:URLRequest
        switch mode {
        case .off:throw Failure.disabled
        case .papers:
            var c=URLComponents(string:"https://api.crossref.org/works")!
            c.queryItems=[URLQueryItem(name:"query.title",value:query),URLQueryItem(name:"filter",value:"has-abstract:true"),URLQueryItem(name:"rows",value:"6"),URLQueryItem(name:"select",value:"title,DOI,abstract,publisher,issued")]
            guard let url=c.url else{throw Failure.invalid}
            req=URLRequest(url:url)
        case .web:
            guard let key,key.hasPrefix("tvly-"),!key.contains("\n") else{throw Failure.missingKey}
            req=URLRequest(url:URL(string:"https://api.tavily.com/search")!)
            req.httpMethod="POST"
            req.setValue("Bearer "+key,forHTTPHeaderField:"Authorization")
            req.setValue("application/json",forHTTPHeaderField:"Content-Type")
            req.httpBody=try JSONSerialization.data(withJSONObject:["query":query,"max_results":3,"search_depth":"basic","include_raw_content":false])
        }
        req.setValue("LifePersonal/0.6.1 (https://github.com/CoCcocStrauss/Life)",forHTTPHeaderField:"User-Agent")
        return req
    }
    static func decode(_ data:Data,mode:SearchChannel)throws->[KnowledgeSource] {
        guard data.count<=1_000_000,let obj=try JSONSerialization.jsonObject(with:data) as? [String:Any] else{throw Failure.invalid}
        var seen=Set<String>()
        let rows:[[String:Any]]
        switch mode {
        case .off:throw Failure.disabled
        case .web: rows=obj["results"] as? [[String:Any]] ?? []
        case .papers:rows=(obj["message"] as? [String:Any])?["items"] as? [[String:Any]] ?? []
        }
        var hits=[KnowledgeSource]()
        var labels=Set<String>()
        for row in rows {
            var hit:KnowledgeSource?
            if mode == .papers {
                guard let doi=row["DOI"] as? String,doi.hasPrefix("10."),doi.contains("/") else{continue}
                hit=KnowledgeSource((row["title"] as? [String])?.first,"https://doi.org/"+doi,row["abstract"] as? String)
                let issued=(row["issued"] as? [String:Any])?["date-parts"] as? [[Int]]
                let year=issued?.first?.first.map{String($0)}
                hit?.publication=[row["publisher"] as? String,year].compactMap{$0}.joined(separator:"  ").brief(70)
            }else{
                hit=KnowledgeSource(row["title"] as? String,row["url"] as? String,row["content"] as? String)
            }
            if let hit,seen.insert(hit.id).inserted,labels.insert(hit.title.folded).inserted {hits.append(hit)}
            if hits.count==3 {break}
        }
        if hits.isEmpty {throw Failure.empty}
        return hits
    }
    func search(_ query:String,mode:SearchChannel,personal:Bool) async throws->[KnowledgeSource] {
        var key:String?
        if mode == .web {
            try Task.checkCancellation()
            #if VERIFY
            throw Failure.missingKey
            #else
            key=try MasterKey.read(personal,service:.tavily)
            #endif
        }
        let req=try Self.request(query,mode:mode,key:key)
        try Task.checkCancellation()
        let (data,response)=try await Self.session.data(for:req)
        guard (response as? HTTPURLResponse)?.statusCode==200 else{throw Failure.invalid}
        return try Self.decode(data,mode:mode)
    }
}

extension Store {
    var knowledge:KnowledgeBase {
        get {book.library ?? KnowledgeBase()}
        set {book.library=newValue}
    }
    // No generated entry, chat, account name, private tag, URL, amount,
    // person or source caption is used as an automatic network query.
    func publicTermAllowed(_ raw:String)->Bool {
        let q=raw.clean.folded
        guard (2...42).contains(q.count),MasterContext.allowed(q),
              q.match(#"^[\p{L}\p{M}][\p{L}\p{M} -]*$"#) != nil,
              !(book.readingTerms ?? [:]).keys.contains(where:q.contains) else{return false}
        return !privateNames.contains{!$0.clean.isEmpty && q.contains($0.folded)}
    }
    func knowledgeInterests()->[KnowledgeInterest] {
        let settings=knowledge
        let pins=settings.subscriptions.map(PublicTopic.named)
        var seen=Set<String>()
        var groups=(pins+PublicTopic.catalog).compactMap{topic -> KnowledgeInterest? in
            guard seen.insert(topic.id).inserted,!settings.blocked.contains(topic.id) else{return nil}
            return KnowledgeInterest(topic:topic,items:[],pinned:pins.contains(topic))
        }
        let limit=shiftDay(now,-90)
        let aliases=book.readingTerms ?? [:]
        let muted=(book.avoid ?? []).map(\.folded)
        var used=Set<UUID>()
        var localTags=[String:KnowledgeInterest]()
        let pool=book.entries.filter { m in
            ([.wish,.clips,.outfit,.places].contains(m.kind) || m.file?.desk.isMedia==true || m.file?.desk=="closet") && m.date>=limit && m.date<=now.addingTimeInterval(60) &&
            m.workspace==nil && m.special==nil && m.hidden==false && !m.confidential && active(m.track) &&
            m.replyTo==nil && m.reference==nil && (m.kind != .wish || m.stage != 2)
        }.sorted{$0.date>$1.date}
        for m in pool {
            guard allowsSources(m,{!$0.hidden && !$0.confidential && active($0.track) && $0.file?.desk != "journal" && ![.journal,.mail,.memory].contains($0.kind)}) else{continue}
            let text=(m.text+" "+(m.file?.tag ?? "")).folded
            guard !text.hasAny(muted),!aliases.keys.contains(where:text.contains),
                  used.insert(m.link ?? m.id).inserted else{continue}
            for i in groups.indices where groups[i].topic.matches(text){groups[i].items.append(m)}
            if let tag=m.file?.tag.clean,(2...42).contains(tag.count),!tag.contains("://") {
                let topic=PublicTopic.named(tag)
                if topic.custom && !seen.contains(topic.id) && !settings.blocked.contains(topic.id) {
                    localTags[topic.id,default:KnowledgeInterest(topic:topic,items:[],pinned:false)].items.append(m)
                }
            }
        }
        groups.append(contentsOf:localTags.values)
        return groups.filter{$0.pinned || $0.items.count>=2}.sorted{a,b in
            if a.pinned != b.pinned{return a.pinned}
            if a.items.count != b.items.count{return a.items.count>b.items.count}
            return (a.items.first?.date ?? .distantPast) > (b.items.first?.date ?? .distantPast)
        }
    }
    func knowledgeFacts()->[(String,String,String)] {
        var lines=[(String,String,String)]()
        let from=shiftDay(now,-30)
        var people=[String:Int]()
        var periods=[0,0,0,0]
        for m in book.entries where m.date<=now.addingTimeInterval(60) && !m.hidden && m.restricted != true && m.privateNote != true && m.workspace==nil && active(m.track) {
            if m.kind == .people && m.visitState == .met && m.date>=from {
                for name in m.attendees {people[name,default:0]+=1}
            }
            if m.kind == .task, m.done,let stamp=m.completed,stamp>=from,stamp<=now,
               allowsSources(m,{!$0.hidden && !$0.confidential}) {
                let h=Calendar.current.component(.hour,from:stamp)
                periods[h<6 ? 0:h<12 ? 1:h<18 ? 2:3]+=1
            }
        }
        if !live.isEmpty {
            lines.append(("flag",tr("当前主线","Current tracks"),live.prefix(4).map{$0.title(en)}.joined(separator:en ? ", ":"、")))
        }
        if let first=people.sorted(by:{$0.value==$1.value ? $0.key<$1.key:$0.value>$1.value}).first,first.value>=2 {
            lines.append(("person.2",tr("近 30 天见面","Meetups in 30 days"),first.key+tr("  \(first.value) 次","  \(first.value) times")))
        }
        if let count=periods.max(),count>=3,let idx=periods.firstIndex(of:count),periods.filter({$0==count}).count==1 {
            let label=(en ? ["After midnight","Morning","Afternoon","Evening"]:["凌晨","上午","下午","晚上"])[idx]
            lines.append(("clock",tr("近 30 天划掉待办最多","Most check-offs in 30 days"),label+tr("  \(count) 件","  \(count) tasks")))
        }
        return lines
    }
    func term(_ topic:PublicTopic,_ mode:SearchChannel)->String {
        mode == .papers ? topic.en:topic.label(en)
    }
    func setKnowledgeMode(_ mode:SearchChannel){
        stopKnowledge()
        var k=knowledge
        k.mode=mode;k.automatic=false;k.share=false
        knowledge=k;knowledgeMessage=""
        cloudContext=MasterContext()
    }
    func forgetKnowledge(_ topic:PublicTopic) {
        stopKnowledge()
        var k=knowledge
        k.subscriptions.removeAll{PublicTopic.named($0).id==topic.id}
        if !k.blocked.contains(topic.id){k.blocked.append(topic.id)}
        k.pages.removeAll{$0.id==topic.id}
        cloudContext=MasterContext()
        knowledge=k
    }
    func stopKnowledge() {
        knowledgeDelay?.cancel();knowledgeDelay=nil
        knowledgeJob?.cancel();knowledgeJob=nil
        knowledgeToken=nil;knowledgeBusy=false
    }
    func scheduleKnowledge(){
        guard knowledgeActive,inUse,url != nil,!storageFailed,!knowledgeBusy,knowledge.automatic,knowledge.mode != .off,
              Date().timeIntervalSince(knowledge.lastTry ?? .distantPast)>=86400 else{return}
        knowledgeDelay?.cancel()
        knowledgeDelay=Task{[weak self] in
            try? await Task.sleep(nanoseconds:1_400_000_000)
            guard !Task.isCancelled,let self,self.knowledgeActive else{return}
            self.refreshKnowledge()
        }
    }
    func refreshKnowledge(_ requested:PublicTopic?=nil){
        let k=knowledge
        guard inUse,!storageFailed,!knowledgeBusy,k.mode != .off else{return}
        let automatic=requested==nil
        let now=Date()
        if automatic {
            guard knowledgeActive,k.automatic,now.timeIntervalSince(k.lastTry ?? .distantPast)>=86400 else{return}
        }
        let groups=knowledgeInterests()
        func previous(_ id:String)->Date {
            k.pages.first{$0.id==id && $0.channel==k.mode}?.date ?? .distantPast
        }
        let options=groups.filter{group in
            if group.localOnly || (group.topic.custom && !publicTermAllowed(group.topic.cn)){return false}
            if let requested{return requested==group.topic}
            return now.timeIntervalSince(previous(group.id))>=7*86400
        }
        guard let chosen=options.min(by:{previous($0.id)<previous($1.id)}) else{return}
        let query=term(chosen.topic,k.mode)
        let ticket=UUID(),service=knowledgeClient,space=personal
        knowledgeToken=ticket;knowledgeBusy=true;knowledgeMessage=""
        if automatic {knowledge.lastTry=now}
        guard !storageFailed else{stopKnowledge();return}
        knowledgeJob=Task{[weak self] in
            let found:[KnowledgeSource]?
            do {found=try await service.search(query,mode:k.mode,personal:space)}
            catch {found=nil}
            guard !Task.isCancelled,let self,self.inUse,self.knowledgeToken==ticket else{return}
            defer {self.knowledgeJob=nil;self.knowledgeToken=nil;self.knowledgeBusy=false}
            var copy=self.knowledge
            guard !self.storageFailed,copy.mode==k.mode,(!automatic || copy.automatic),
                  self.knowledgeInterests().contains(where:{$0.topic==chosen.topic && !$0.localOnly}),
                  !chosen.topic.custom || self.publicTermAllowed(query) else{return}
            guard let found,!found.isEmpty else{
                self.knowledgeMessage=self.tr("检索未完成，保留上次结果。","Search unavailable. Previous results kept.")
                return
            }
            let prior=copy.pages.first{$0.id==chosen.id}
            let old=Set(prior?.sources.map(\.id) ?? [])
            let page=KnowledgePage(id:chosen.id,term:query,channel:k.mode,date:Date(),sources:found,previousDate:prior?.date,newSources:found.filter{!old.contains($0.id)}.count)
            copy.pages.removeAll{$0.id==page.id}
            copy.pages.insert(page,at:0)
            copy.pages=Array(copy.pages.prefix(48))
            self.knowledge=copy
        }
    }

    func knowledgeQuestion(_ text:String,_ state:Dialogue)->Bool{
        let q=text.speech
        guard !state.listening,state.pending==nil,state.queued==nil,state.review==nil,state.lookup==nil,
              let origin=state.lastMessage else{return false}
        let asking=q.hasAny(["我最近在关注什么","我最近喜欢什么","你对我了解多少","你对我有什么了解","你记得我什么","你知道我什么","what do you know about me","what am i interested in"])
        guard asking || q.contains("知识库") || q.contains("my knowledge") else{return false}
        update(origin){$0.restricted=true}
        let groups=knowledgeInterests()
        var lines=[String]()
        if asking {
            let names=groups.filter{!$0.items.isEmpty}.prefix(3).map{group in
                group.topic.label(en)+tr("（\(group.items.count) 条）"," (\(group.items.count))")
            }
            if !names.isEmpty {lines.append(tr("最近 90 天，你留下了这些线索\n","In the past 90 days\n")+names.joined(separator:en ? ", ":"、"))}
            lines += knowledgeFacts().map{$0.1+"  "+$0.2}
        }else{
            let matched=groups.filter{$0.topic.matches(q)}
            if matched.isEmpty && q.hasAny(["打开","看看","open","show"]){push(.knowledge);return true}
            for group in matched.prefix(2) {
                let label=group.topic.label(en)
                let evidence=group.items.prefix(2).map{$0.display(en).brief(44)}.joined(separator:"\n")
                var parts=[label]
                if !evidence.isEmpty{parts.append(evidence)}
                if let page=knowledge.pages.first(where:{$0.id==group.id}),let hit=page.sources.first {
                    parts.append(hit.title)
                    if !hit.excerpt.isEmpty {parts.append(hit.excerpt.brief(125))}
                    parts.append(page.channel.label(en)+"  "+shortDate(page.date,en))
                }
                lines.append(parts.joined(separator:"\n"))
            }
        }
        let body=lines.isEmpty ? tr("这部分我还没有足够的记录。","I don’t have enough records for that yet."):lines.joined(separator:"\n\n")
        respond(body,body,Dialogue(topic:"knowledge",lastMessage:origin),buttons:["knowledge"])
        return true
    }
    // Never inject raw notes, identities, local counts, pages or private titles.
    // For an explicitly shared, read-only turn, send only public excerpts
    // related to the topic that the user actually named in that turn.
    func publicContext(_ masked:String)->String? {
        let k=knowledge
        guard k.share,k.mode != .off,!k.pages.isEmpty,!masked.folded.hasAny(["不要联网","别引用","不用参考","不用搜索","不要搜索","no sources","don’t search","don't search"]) else{return nil}
        let named=k.pages.filter{page in page.channel==k.mode && Date().timeIntervalSince(page.date)<30*86400 &&
            (PublicTopic.catalog.first{$0.id==page.id}?.matches(masked.folded) ?? masked.folded.contains(page.term.folded))}
        guard !named.isEmpty else{return nil}
        let active=Set(knowledgeInterests().filter{!$0.localOnly}.map(\.id))
        let selected=named.filter{active.contains($0.id)}.prefix(2).flatMap{$0.sources.prefix(2)}
        guard !selected.isEmpty else{return nil}
        let values=selected.map{["source":$0.url.host ?? "","title":$0.title,"excerpt":$0.excerpt]}
        guard let bytes=try? JSONSerialization.data(withJSONObject:values),let result=String(data:bytes,encoding:.utf8) else{return nil}
        return result
    }
}
