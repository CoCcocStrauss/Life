import Foundation

// One local vocabulary for chat, the editor, the chart and Atlas. Values
// never enter the conversation provider, including fragments that only amend
// a pending measurement. A short meal label is an interpretation, not a fact.
struct ReadingDetail:Codable,Equatable {
    var note=""
    var afterMinutes:Int?
    var tentative=false
    var suppliedTime=false
    var abbreviation:String?
}

enum ReadingLexicon {
    static let metricNames=[
        ["体重","weight","weigh in","称重"],
        ["血糖","blood glucose","blood sugar","glucose","指尖糖"]
    ]
    static let phases:[(String,[String])]=[
        ("fasting",["空腹","fasting"]),
        ("before",["餐前","饭前","before eating","before a meal","before breakfast","before dinner"]),
        ("after",["餐后","饭后","吃完饭后","after eating","after meal","after a meal","after breakfast","after lunch","after dinner"]),
        ("bed",["睡前","bedtime","before bed"])
    ]
    static let units=[["kg","公斤","千克","斤","lb","lbs"],["mmol/l","mg/dl"]]
    static let duration=#"([一二两三四五六七八九十0-9]+(?:\.\d+)?)\s*(小时|分钟|hours?|hrs?|h\b|minutes?|mins?)"#
    static func alias(_ text:String,table:[String:String])->String {
        var result=text
        for key in table.keys.sorted(by:{$0.count>$1.count}) where !key.isEmpty {
            if let value=table[key] {result=result.replacingOccurrences(of:key,with:value,options:.caseInsensitive)}
        }
        return result
    }
    static func normalize(_ token:String)->String {
        switch token.folded {
        case "公斤","千克","kg":return "kg"
        case "lbs","lb":return "lb"
        case "mg/dl":return "mg/dL"
        case "mmol/l":return "mmol/L"
        default:return token
        }
    }
    static func phaseTitle(_ key:String?,en:Bool)->String {
        guard let key else{return ""}
        switch category(key) {
        case "before":return en ? "Before meal":"餐前"
        case "after":return en ? "After meal":"餐后"
        case "fasting":return en ? "Fasting":"空腹"
        case "bed":return en ? "Bedtime":"睡前"
        default:return ""
        }
    }
    static func category(_ raw:String?)->String? {
        guard let raw,!raw.isEmpty else{return nil}
        return phases.first{$0.1.contains(raw.folded)}?.0 ?? raw
    }
    static func isQuery(_ q:String)->Bool{
        q.hasAny(["查一下","查查","查找","历史","几次","哪次","哪些","多少","最高","最低","几天","有没有","平均","几号","变化","趋势","上一次","上次","对比","超过","低于","高于","几条","什么水平","正常吗","怎么办","怎么回事","是不是","为什么","要不要","how many","show me","what was","what is","average","higher than","is this","is it","my last"])
    }
    static func amount(_ word:String)->Double? {Double(word) ?? Moment.number(word).map(Double.init)}
}

extension Item {
    var readingPhase:String? {ReadingLexicon.category(category)}
    func readingContext(_ en:Bool)->String {
        var phase=ReadingLexicon.phaseTitle(category,en:en)
        if let minutes=reading?.afterMinutes,readingPhase=="after" {
            let duration=minutes%60==0 ? "\(minutes/60)"+(en ? " h":" 小时"):"\(minutes)"+(en ? " min":" 分钟")
            phase=en ? duration+" after meal":"餐后 "+duration
        }
        return phase
    }
    func readingCaption(_ en:Bool,now:Date)->String {
        let day=sameDay(date,now) ? (en ? "Today":"今天"):sameDay(date,shiftDay(now,-1)) ? (en ? "Yesterday":"昨天"):shortDate(date,en)
        let clock=reading?.suppliedTime==true ? date.formatted(.dateTime.hour(.twoDigits(amPM:.omitted)).minute(.twoDigits).locale(Locale(identifier:"en_GB"))) : ""
        return [day,clock,reading?.tentative==true ? "":readingContext(en)].filter{!$0.isEmpty}.joined(separator:"  ")
    }
    func readingSummary(_ en:Bool,now:Date)->String{
        let heading=[display(en),measure ?? "",unit ?? ""].joined(separator:" ")
        var lines=[heading,readingCaption(en,now:now)]
        if let note=reading?.note,!note.isEmpty {lines.append(note.brief(60))}
        if reading?.tentative==true {
            let term=reading?.abbreviation ?? ""
            lines.append(en ? "Does “\(term)” mean \(readingContext(true))?":"「\(term)」是指\(readingContext(false))吗？")
        } else if en {
            lines.append("Save this reading?")
        }
        return lines.joined(separator:"\n")
    }
}

struct ReadingSlots {
    var metric:Int?
    var value:String?
    var unit:String?
    var phase:String?
    var minutes:Int?
    var abbreviation:String?
    var note:String?
    var day:Date?
    var time:String?
    var invalid=false
    var conflicts=false
    var hasChange:Bool {value != nil || time != nil || phase != nil || unit != nil || day != nil || note != nil}
    init(_ line:String,now:Date){
        var body=line.precomposedStringWithCompatibilityMapping.lowercased()
        let lex=ReadingLexicon.self
        for i in lex.metricNames.indices {
            if let key=lex.metricNames[i].first(where:body.contains) {
                if metric != nil {conflicts=true}
                metric=i;body=body.replacingOccurrences(of:key,with:" ")
            }
        }
        for i in lex.units.indices {
            if let symbol=lex.units[i].sorted(by:{$0.count>$1.count}).first(where:body.contains) {
                if let metric,metric != i {conflicts=true}
                unit=lex.normalize(symbol);body=body.replacingOccurrences(of:symbol,with:" ")
            }
        }
        if let tag=body.match(#"(?:餐|饭后)\s*([一二两三四五六七八九1-9])(?![\d.点时]|小时|分钟)"#) {
            abbreviation=tag[0]
            minutes=Moment.number(tag[1]).map{$0*60};phase="after"
            body=body.replacingOccurrences(of:tag[0],with:" ")
        }
        for (key,terms) in lex.phases {
            if let word=terms.sorted(by:{$0.count>$1.count}).first(where:body.contains) {
                phase=key;body=body.replacingOccurrences(of:word,with:" ")
            }
        }
        if phase=="after",let m=body.match(lex.duration),let length=lex.amount(m[1]),length.isFinite,length>0,length<1441 {
            let min=Int((m[2].hasAny(["分","min"]) ? length:length*60).rounded())
            if (1...1440).contains(min) {minutes=min}else{invalid=true}
            body=body.replacingOccurrences(of:m[0],with:" ")
        }
        body=body.replacingOccurrences(of:"昨晚",with:"昨天晚上").replacingOccurrences(of:"昨夜",with:"昨天晚上")
        let moment=Moment(body,now:now)
        invalid = invalid || moment.invalid
        day=moment.date;time=moment.clock
        body=moment.rest
        if let remark=line.match(#"(?:备注(?:是|为)?[：:\s]*|(?:刚)?吃了?|喝了|note[: ]+)([^，,。！!?？\n]{1,100})$"#),!remark[0].hasAny(["血糖","体重"]){
            note=remark[0].dropPattern(#"^(?:备注(?:是|为)?[：:\s]*|note[: ]+)"#)
            body=body.replacingOccurrences(of:remark[0].lowercased(),with:" ")
        }
        if let n=body.match(#"(?<![0-9.])([+-]?\d{1,6}(?:\.\d{1,3})?)(?![\d.])"#) {
            let remaining=body.dropPattern(#"(?<![0-9.])[+-]?\d{1,6}(?:\.\d{1,3})?(?![\d.])"#)
            let numbers=body.filter(\.isNumber).count-remaining.filter(\.isNumber).count
            if numbers != n[1].filter(\.isNumber).count {conflicts=true}
            if let x=Double(n[1]),x>0,x.isFinite {value=n[1]}else{invalid=true}
        }
    }
}

extension Store {
    func readingTurn(_ raw:String,_ state:Dialogue,linked:Bool)->Bool {
        let q=raw.speech
        guard let origin=state.lastMessage,!state.listening,book.automaticFiling != false,raw.count<600,
              !PersonalReading.decline(q),!q.hasAny(["日记","journal","密码","电话","验证码","sk-"]) else{return false}
        if let teach=q.match(#"^(?:以后)?(?:我说|我写|把|叫|简称|remember )\s*[「“]?([^\d，,。！?？「」“”\s]{2,14})[」”]?\s*(?:就是指|就是|是指|指的是|代表|=| means )\s*(体重|血糖|空腹|睡前|餐前|餐后(?:[一二两三四五六0-9]{1,2}小时)?)$"#){
            update(origin){$0.restricted=true}
            var table=book.readingTerms ?? [:];table[teach[1]]=teach[2];book.readingTerms=table
            respond("以后「\(teach[1])」就按\(teach[2])理解。","I’ll read “\(teach[1])” as \(teach[2]).",Dialogue(lastMessage:origin))
            return true
        }
        if let drop=q.match(#"^(?:忘掉简称|删除简称|forget shorthand )\s*(.+)$"#),book.readingTerms?[drop[1]] != nil{
            update(origin){$0.restricted=true};book.readingTerms?.removeValue(forKey:drop[1])
            respond("这个简称删掉了。","Removed that shorthand.",Dialogue(lastMessage:origin));return true
        }
        let line=ReadingLexicon.alias(raw,table:book.readingTerms ?? [:])
        let explicit=ReadingLexicon.metricNames.joined().contains{line.folded.contains($0)}
        let draft=linked && state.queued?.reading != nil ? state.queued:nil
        let saved=linked && state.topic=="record" && state.scope == .measure ? item(state.source):nil
        let correction=q.hasAny(["改成","改为","改到","更正","其实","不对","应该是","补充","备注","其实是","写错","说错","刚才那","i meant","correction","actually","make that"])
        let follows=draft != nil || (correction && saved?.reading != nil)
        guard explicit || follows else{return false}
        guard !SkillPolicy.conversationOnly(raw),!ReadingLexicon.isQuery(q),
              !q.hasAny(["明天","下周","提醒我","计划","目标","打算","假如","如果","明早","以后再","不用","不记","不是我的","朋友的","她的","他的","明晚","tomorrow","i want","i will","remind"]) else{return false}
        if !explicit && (MeetupWords.affirmative(q) || ["是","是的","嗯","好","对","确认","行","算了","取消","不了","就这样","no","ok","yes","cancel"].contains(q)){return false}
        let slots=ReadingSlots(line,now:now)
        if !explicit,!correction,slots.phase==nil,slots.time==nil,slots.note==nil,
           q.match(#"^[\d.]+\s*(?:kg|lb|斤|公斤|mg/dl|mmol/l)?$"#)==nil {return false}
        guard slots.value != nil || slots.invalid || slots.conflicts || follows && slots.hasChange else{return false}
        let previous=draft ?? (correction ? saved:nil)
        guard let key=slots.metric ?? previous.map({$0.numericMetric(0) ? 0:1}) else{return false}
        update(origin){$0.restricted=true}
        var d=Dialogue(lastMessage:origin)
        let prior=previous.flatMap{$0.numericMetric(key) ? $0:nil}
        if draft != nil {d.filingOrigin=state.filingOrigin}
        guard !slots.invalid,!slots.conflicts else{
            respond("这里的时间、数值或单位我没分清。可以分开说吗？","I couldn’t separate the time, value and unit. Can we take one reading at a time?",d);return true
        }
        guard let value=slots.value ?? prior?.measure else{
            respond("这次的读数是多少？","What was the reading?",d);return true
        }
        var row=prior ?? Item(kind:.measure,text:key==0 ? "体重":"血糖",english:key==0 ? "Weight":"Glucose",mine:true,restricted:true)
        let inherited=book.entries.last{$0.numericMetric(key) && !$0.hidden && ReadingLexicon.units[key].contains($0.numericUnit(key).folded)}
        let suggested=key==0 ? "kg":"mmol/L"
        row.measure=value
        row.unit=slots.unit ?? prior?.unit ?? inherited?.numericUnit(key) ?? suggested
        var detail=row.reading ?? ReadingDetail()
        if let phase=slots.phase,key==1{
            row.category=phase
            detail.afterMinutes=slots.minutes
            detail.abbreviation=slots.abbreviation
            detail.tentative=slots.abbreviation != nil
        }
        if let note=slots.note {detail.note=note}
        let calendar=Calendar.current
        let date=slots.day ?? prior?.date ?? now
        let old=calendar.dateComponents([.hour,.minute],from:prior?.date ?? now)
        let parts=slots.time?.split(separator:":").compactMap{Int($0)} ?? []
        let h=parts.count==2 ? parts[0]:(old.hour ?? 0)
        let m=parts.count==2 ? parts[1]:(old.minute ?? 0)
        guard dayStart(date)<=dayStart(now),let when=calendar.date(bySettingHour:h,minute:m,second:0,of:date) else{
            respond("是哪天量的？","Which day did you measure it?",d);return true
        }
        row.date=when;detail.suppliedTime=detail.suppliedTime || slots.time != nil
        row.time=detail.suppliedTime ? clockLabel(h*60+m):""
        row.reading=detail
        if let same=book.entries.last(where:{$0.numericMetric(key) && !$0.hidden && $0.date==row.date && $0.measure==value && $0.unit==row.unit && $0.id != row.id}) {
            respond("这次读数已经有了。","This reading is already here.",d,reference:same.id);return true
        }
        saveFromChat(row,d,ask:true)
        return true
    }
}
