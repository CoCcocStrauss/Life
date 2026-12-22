import Foundation

extension Kind {
    static let rooms:[Kind]=[.people,.things,.wish,.clips,.care,.finance,.places,.pages]
    var areaSymbol:String {
        ["person.2","shippingbox","heart","bookmark","waveform.path.ecg","creditcard","map","book"][Kind.rooms.firstIndex(of:self) ?? 0]
    }
    func areaTitle(_ en:Bool)->String {
        (en ? ["People","Things","Wishes","Collection","Health","Money","Places","Notes"]:["人际","物品","心愿","收藏","健康","财务","去处","手记"])[Kind.rooms.firstIndex(of:self) ?? 0]
    }
}

struct Desk:Identifiable {
    var id:String,cn:String,english:String,symbol:String
    var room:Kind
    var legacy:Kind?
    func title(_ en:Bool)->String {en ? english:cn}
    var kind:Kind{legacy ?? room}
    static let all:[Desk]={
        var items=[Desk]()
        func row(_ room:Kind,_ list:String) {
            for v in list.split(separator:"|") {
                let a=v.split(separator:",").map(String.init)
                items.append(Desk(id:a[0],cn:a[1],english:a[2],symbol:a[3],room:room,legacy:a.count>4 ? Kind(rawValue:a[4]):nil))
            }
        }
        row(.people,"map,关系图,Circles,circle.hexagongrid|visit,约见,Meetups,person.2|want,想认识,Meet next,person.badge.plus|meet,下次见,Next time,bubble.left.and.bubble.right,meet|profile,人物,Profiles,person.crop.circle|edge,谁认识谁,Connections,point.3.connected.trianglepath.dotted|contact,联系,Contact,phone|feeling,相处,Feelings,heart.text.square|introduce,牵线,Introduce,link|birthday,生日,Birthdays,birthday.cake,birthday|gift,礼物往来,Gifts,gift,gift")
        row(.things,"closet,衣柜,Wardrobe,tshirt|outfit,今日穿搭,Outfits,hanger,outfit|location,物品,Items,shippingbox,location|borrow,借还,Loans,arrow.left.arrow.right|shelf,美妆,Beauty,wand.and.stars|stock,库存,Supplies,cart|warranty,保修,Warranty,doc.plaintext")
        row(.wish,"buy,想买,To buy,bag|try,想体验,To try,ticket|learn,想学,To learn,book|fulfilled,实现了,Realized,checkmark.circle|dream,想成为,Someday,sparkles|released,放下了,Let go,leaf")
        row(.clips,"video,视频,Videos,play.rectangle|link,图文,Links,photo.on.rectangle|material,资料,Resources,doc.text|board,灵感板,Moodboard,rectangle.split.2x2|saved,动态收藏,Bookmarks,bookmark,chat")
        row(.care,"activity,运动,Exercise,figure.walk|measure,指标,Metrics,waveform.path.ecg,measure|symptom,身体感受,Body,heart|doctor,就医,Visits,stethoscope|report,报告,Reports,doc.richtext|mood,心情,Mood,face.smiling,mood|therapy,咨询,Therapy,bubble.left|medicine,用药,Medication,pills|watch,观察,Observe,eye|cycle,周期,Cycle,calendar|sleep,睡眠,Sleep,moon")
        row(.finance,"expense,收支,Payments,creditcard,expense|bill,账单,Bills,creditcard|subscription,订阅,Recurring,repeat|refund,报销,Claims,doc.plaintext|income,收入,Income,banknote|budget,预算,Budget,chart.pie|balances,往来,Balances,arrow.left.arrow.right|loan,借款,Loans,arrow.left.arrow.right|transfer,转账,Transfer,arrow.left.arrow.right")
        row(.places,"go,想去,To go,mappin|went,去过,Visited,flag|food,餐厅,Dining,fork.knife|trip,旅行,Trips,airplane")
        row(.pages,"reading,书,Books,book,note|film,电影,Films,film,note|music,音乐,Music,music.note,note|journal,日记,Journal,book,journal|note,灵感,Ideas,square.and.pencil,note|decision,决定,Decisions,signpost.right|letter,信箱,Letters,envelope|first,第一次,Firsts,sparkle|lesson,经验,Lessons,lightbulb|version,版本回顾,Updates,arrow.triangle.2.circlepath|memory,往事,Memories,clock.arrow.circlepath,memory")
        return items
    }()
    static let byID=Dictionary(uniqueKeysWithValues:all.map{($0.id,$0)})
    static func named(_ id:String)->Desk {byID[id] ?? byID["board"]!}
    var virtual:Bool {["map","fulfilled","released"].contains(id)}
    var isPerson:Bool {["profile","want"].contains(id)}
    var peer:Bool {["edge","introduce"].contains(id)}
    var photos:Bool {room != .people || isPerson || id=="visit"}
    var amount:Bool {room == .finance || ["closet","buy","shelf"].contains(id)}
    var toggle:Bool {["borrow","stock","refund","loan","watch","introduce","bill","subscription","want","go"].contains(id)}
    func matches(_ m:Item)->Bool {
        switch id {
        case "saved":return m.saved
        case "fulfilled":return m.kind == .wish && m.done
        case "released":return m.kind == .wish && m.stage==2
        default:
            if ["reading","film","music"].contains(id){return m.file?.desk==id}
            if let legacy {return m.kind==legacy && m.workspace==nil && (legacy != .note || m.file==nil || m.file?.desk=="note")}
            return m.file?.desk==id && (room != .wish || !m.done && m.stage != 2)
        }
    }
}
struct Detail:Codable,Equatable {
    var desk:String
    var note=""
    var url=""
    var place=""
    var tag=""
    var marker=""
    var peer=""
    var closeness=1
    var photo:String?
    var attachment:String?
    var wears:[Date]?
    var intro:Bool?
    var topic:String?
    var discussed:Bool?
    var sessionBefore:String?
    var sessionNext:String?
    var additionalGuests:[String]?
    var clothingSlot:Int?
}
struct WebClip {
    let url:URL
    var title:String
    static func parse(_ text:String)->WebClip?{
        guard let m=text.match(#"https?://[^\s，。！？；、）】「」<>“”]+"#) else{return nil}
        let link=m[0].trimmingCharacters(in:CharacterSet(charactersIn:"!.,;:)]}"))
        guard let u=URL(string:link),let host=u.host,!host.isEmpty,u.user==nil,u.password==nil else{return nil}
        let title=text.replacingOccurrences(of:m[0],with:" ").dropPattern(#"^(?:\d{1,3}\s+|收藏(?:一下)?|保存|存下|save\s+)?\s*|发布了?一篇小红书笔记.*|[，,]?\s*复制(?:本条|此条).*"#).clean
        return WebClip(url:u,title:title.isEmpty ? host:title.brief(110))
    }
    var xhs:Bool {let h=url.host?.lowercased() ?? "";return ["xiaohongshu.com","xhslink.com","xhslink.cn","rednote.com"].contains{h==$0 || h.hasSuffix("."+$0)}}
    var key:String {
        if xhs {return (url.host ?? "")+url.path}
        return url.absoluteString
    }
}
extension Item {
    var desk:Desk? {file.flatMap{Desk.byID[$0.desk]}}
    var confidential:Bool {
        if restricted==true || privateNote==true || workspace != nil || file?.desk=="therapy" {return true}
        if [.care,.finance,.people,.measure,.expense,.mood,.gift,.birthday,.meet].contains(kind) {return true}
        return file?.desk=="letter"
    }
    var searchKey:String {
        var parts=[text,english ?? "",person,regimen ?? "",measure ?? "",unit ?? ""]
        if let f=file {parts += [f.peer,f.note,f.tag,f.place,f.topic ?? "",f.marker]}
        if let more=file?.additionalGuests {parts += more}
        if let review {parts.append(contentsOf:review.past.map(\.note));parts.append(review.by)}
        if let answers {parts.append(contentsOf:answers.values)}
        return parts.joined(separator:" ")
    }
    func stateLabel(_ en:Bool)->String{
        if let visitState{return visitState.label(en)}
        if kind == .wish {
            return (en ? ["Wish","Considering","Let go","Realized"]:["心动","考虑中","放下了","实现了"])[done ? 3:min(2,max(0,stage ?? 0))]
        }
        return done ? (en ? "Done":"完成"):(en ? "Open":"进行中")
    }
}
extension Store {
    var rooms:[Kind] {
        let order=(book.doorOrder ?? []).filter{Kind.rooms.contains($0)}
        return order+Kind.rooms.filter{!order.contains($0)}
    }
    func tools(_ room:Kind)->[Desk] {
        Desk.all.filter{$0.room==room && !["want","meet","reading","film","music","balances"].contains($0.id)}
    }
    func records(_ room:Kind)->[Item] {
        let old=Desk.all.filter{$0.room==room}.compactMap(\.legacy).filter{$0 != .chat}
        return book.entries.filter{m in
            m.workspace==nil && !(m.file?.desk.isMedia ?? false) && (m.kind==room || old.contains(m.kind) && m.special==nil && m.replyTo==nil)
        }.sorted{$0.date>$1.date}
    }
    func openTool(_ t:Desk,create:Bool=false){
        if !create && (t.id=="therapy" || t.id=="letter") {push(.desk(t.id));return}
        if !create && t.id=="mood" {metricRequest=3;push(.screen(.family("measure")));return}
        if !create && t.id.isMedia {familySelection["media"]=["reading","film","music"].firstIndex(of:t.id);push(.screen(.family("media")));return}
        if !create && ["visit","want","meet"].contains(t.id){push(.desk("visit"));return}
        if ["visit","want","meet"].contains(t.id){
            push(create ? .appointment(nil,"",.idea):.desk("visit"));return
        }
        if !create,let root=Family.root(t.id){
            if root != t.id {familySelection[root]=Family.sets[root]?.firstIndex(of:t.id) ?? 0}
            push(.screen(.family(root)));return
        }
        if create && t.id=="balances" {push(.entry("expense",nil,nil));return}
        if create && (t.id.isMedia || t.room == .finance || ["mood","location"].contains(t.id)) {push(.entry(t.id,nil,nil));return}
        if t.id=="profile" && !create {push(.section(.people));return}
        if t.id=="map" {push(.desk(t.id));return}
        if let old=t.legacy {
            if old == .outfit {push(create ? .entry("outfit",nil,nil):.desk("outfit"))}
            else {push(create && old != .chat ? .write(old,nil):.list(old))}
        } else if create && !t.virtual {push(.entry(t.id,nil,nil))}
        else {push(.desk(t.id))}
    }
    func editRecord(_ m:Item) {
        if m.file?.desk=="letter" {push(.desk("letter"));return}
        if let key=m.workspace,let w=studio.tools.first(where:{$0.id==key}){push(.screen(.customEntry(w.id,m.id,"")));return}
        if m.breathing != nil || m.checkInMood != nil || m.file?.desk.isMedia==true {push(.task(m.id));return}
        if m.kind == .expense || m.kind == .location || m.kind == .mood {push(.entry(m.kind.rawValue,m.id,nil));return}
        if let state=m.visitState {push(.appointment(m.id,m.person,state))}
        else if let file=m.file {push(.entry(file.desk,m.id,nil))}
        else {push(.task(m.id))}
    }
    func existing(_ m:Item)->Item?{
        if let key=m.file.flatMap({WebClip.parse($0.url)?.key}) {
            return book.entries.first{$0.kind == .clips && $0.id != m.id && $0.file.flatMap{WebClip.parse($0.url)?.key}==key}
        }
        if m.file?.desk=="profile" {return profile(m.person).flatMap{$0.id==m.id ? nil:$0}}
        if m.file?.desk=="edge" {
            let pair=Set([m.person.folded,m.file!.peer.folded])
            return book.entries.first{$0.id != m.id && $0.file?.desk=="edge" && Set([$0.person.folded,$0.file!.peer.folded])==pair}
        }
        return nil
    }
    func saveRecord(_ m:Item){
        if let i=book.entries.firstIndex(where:{$0.id==m.id}) {
            let old=book.entries[i]
            recordTransition(old,m)
            if m.file?.desk=="profile",old.file?.desk=="profile",m.person != old.person {
                var b=book
                for j in b.entries.indices {
                    var other=b.entries[j]
                    if other.person.folded==old.person.folded && other.kind != .location {other.person=m.person}
                    if let id=other.workspace,let tool=toolByID(id){
                        for f in tool.fields where f.type==2 && other.answers?[f.id]?.folded==old.person.folded{
                            other.answers?[f.id]=m.person
                        }
                    }
                    if other.file?.peer.folded==old.person.folded {other.file?.peer=m.person}
                    if other.kind == .birthday && other.text.folded==old.person.folded {other.text=m.person;other.english=nil}
                    if let guests=other.file?.additionalGuests {
                        other.setAttendees([other.person]+guests.map{$0.folded==old.person.folded ? m.person:$0})
                    }
                    if other.file?.desk=="edge",other.text==b.entries[j].person+" ↔ "+(b.entries[j].file?.peer ?? "") {other.text=other.person+" ↔ "+(other.file?.peer ?? "")}
                    b.entries[j]=other
                }
                b.entries[i]=m; book=b
                history=history.map{$0 == .person(old.person) ? .person(m.person):$0}
            } else {book.entries[i]=m}
        }else {add(m)}
    }
    func profile(_ name:String)->Item? {book.entries.last{$0.file?.desk=="profile" && $0.person.folded==name.folded}}
    var names:[String] {
        let rows=records(.people)
        var seen=Set<String>()
        return rows.flatMap{m -> [String] in
            if m.kind == .birthday {return [m.text]}
            if m.file?.desk=="want" && !m.done || m.file?.intro==true && m.visitState != .met {return []}
            if m.file?.desk=="introduce" {return []}
            if m.visitState != nil {return m.attendees}
            return [m.person,m.file?.desk=="edge" ? (m.file?.peer ?? ""):""]
        }.filter{!$0.isEmpty && seen.insert($0.folded).inserted}
    }
    func withPerson(_ name:String)->[Item] {
        book.entries.filter {m in
            m.kind == .birthday && m.text.folded==name.folded ||
            m.kind != .location && (m.hasPerson(name) || m.file?.peer.folded==name.folded)
        }.sorted{$0.date>$1.date}
    }
    func connections(_ name:String)->[String] {
        Array(Set(withPerson(name).filter{$0.file?.desk=="edge"}.compactMap{$0.person.folded==name.folded ? $0.file?.peer:$0.person})).sorted()
    }
    func meetings(_ name:String)->[Item] {
        withPerson(name).filter{$0.visitState == .met && $0.date<=now.addingTimeInterval(90)}
    }
}

extension Store {
    func fulfill(_ wish:Item,closet:Bool,ledger:Bool) {
        guard wish.file?.desk=="buy",wish.done else{return}
        var b=book
        if closet && !b.entries.contains(where:{$0.link==wish.id && $0.file?.desk=="closet"}) {
            var piece=Item(kind:.things,text:wish.text,date:wish.completed ?? Date(),mine:true,link:wish.id,cents:wish.cents)
            piece.file=Detail(desk:"closet",tag:wish.file?.tag ?? "",photo:wish.file?.photo)
            b.entries.append(piece)
        }
        if ledger,let price=wish.cents,!b.entries.contains(where:{$0.link==wish.id && $0.kind == .expense}){
            b.entries.append(Item(kind:.expense,text:wish.text,date:wish.completed ?? Date(),mine:true,link:wish.id,cents:price))
        }
        book=b
    }
}
