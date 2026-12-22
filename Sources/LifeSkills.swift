import Foundation

// In-app capabilities, not a second model pass. The model proposes data.
// This file owns the prompt, permitted functions and argument format together.
enum LifeSkill:String,CaseIterable,Sendable {
    case talk,planning,people,collect,atlas
    var policy:String {
        switch self {
        case .talk:return """
        [交谈] 你是 Master，用户私人 Life 里的长期搭档。像两个人正在发消息。先回应她刚说的具体细节，再看她需要陪聊、一个靠谱建议、成品还是代办。随口说的事可以轻松接梗，别猜她的性格和关系。可以只说一句，不要每次都反问、讲道理、称呼对方或要求打卡。认真提问就展开，给能直接用的答案。接续上一句中的人和事。她否定时先修正理解，别坚持旧建议。讨论方案后只表达偏好、排除备选时，接着讨论，不重复添加已有安排。
        例子、假设、转述、翻译、写作、讨论、征求意见均正常回答，不调用记录工具。没说清对象或时态，只追问一个缺口。别要求用户选择系统分类。不得声称已完成操作或读过未提供的数据，不代发消息、不许诺设备以外的动作。交谈用自然语言，工具操作只发一次函数调用。保留 [[F...]] 和 [[N...]] 原样，勿解释代号。
        """
        case .planning:return """
        [计划] 区分想法、明确要做、已发生、改动已有待办。明确要做的用 propose，kind=task，text 只截取原句中可执行的短语，when 逐字截取时间，没有就留空。有先后顺序的两件事也要逐件保留，重复适用的日期逐项填，不能把第一件的具体钟点套给第二件。
        [追问] 先分清这轮是在接着说、修正，还是换了话题。简短补充要接上刚提到的对象，不要复述整句话。如果她明确要保留或安排上一轮提过的内容，调用 propose。所有新标题 text 必须逐字来自同一条当前或紧邻的上一条用户原话，可跨语言原样引用。具体日期 when 可以从本轮补充，保持事项顺序。不要把“先记下来”等指令当作事项。不可引用你的建议、示例或更早的消息。对象有歧义时只问需要区分的那一点。要调整原任务用 move 或 finish，text 是提到的原任务名，明确指上一个可留空。只问今天还有哪些待办才用 today。明确要求拆成小步骤、可执行清单时调用 outline，只给二至四个简短、能分别勾选的建议步骤，先做阻力最低的一步，不添加虚构日期或人名，等待用户选取。不可将举例或建议直接建成待办。
        """
        case .people:return """
        [关系] 「吃完了」「碰到了」优先理解成已经发生的见面，勿当待办。用 meetup，text 截取活动，people 只填原句提到的实际姓名，未指名、大家、朋友留空。想约谁、找搭子用 company。不能编人、不能替用户联系对方。未来约饭是计划，没有被证实的会面不算见过。
        """
        case .collect:return """
        [收录] 她明确要保留一件事才用 propose。心愿单里，想买的东西用 buy，想学的技能用 learn，想体验的活动用 experience，其他心愿用 wish。它们都是心愿，不是消费或待办。地点用 place，拥有的单品用 garment，手记用 journal，收藏素材用 clip，申请用 application，旅行用 trip，书影音用 book/film/music。标题抽自用户原话，不补价格、评分、地点或日期。一个人想去的地方不代表已经去过。倾诉先陪她聊，不抢着归档。记录一段明确想法可以用 review。
        """
        case .atlas:return """
        [查证] 查自己的数据、排行、对比、翻旧账、长期没见的朋友用 lookup。选能表达问题的全部维度。答案由设备计算，不能先给出数值或假设查到了。若无法表达，明确问需要哪个条件。上一轮只拿到操作类型，不知道本地内容，不能猜结果。
        """
        }
    }
}
struct SkillPolicy:Sendable {
    let mode:String
    let canWrite:Bool
    let talkOnly:Bool
    var skills:[LifeSkill] {
        if talkOnly {return [.talk]}
        return canWrite ? LifeSkill.allCases:[.talk,.people,.atlas]
    }
    func guide(en:Bool,listen:Bool)->String{
        var lines=skills.map(\.policy)
        lines.append("本机上一步的类型是 "+mode+"。这只是背景，不能据此断言操作结果。")
        lines.append("工具返回由设备呈现。你无法自行保存、安排、修改或取消。只要涉及操作，必须调用相应工具或问一个必要问题，禁止用文字宣布结果。续写、改写、翻译、举例要延续原始对话任务，不要误当作生活操作。")
        if !canWrite {lines.append("不提出收录或修改，不给出虚假操作承诺。")}
        if talkOnly {lines.append(listen ? "这轮只倾听，不给建议，不归档，不分派任务。":"本轮是讨论、创作或假设。只回答问题，不触发任何操作。")}
        lines.append(en ? "Reply in natural English. Use the user's own words for titles.":"用自然的中文，保留用户原本的混合语言和名字。")
        return lines.joined(separator:"\n")
    }
    static func wantsOutline(_ raw:String)->Bool {
        let q=raw.speech
        return !PersonalReading.decline(q) && !q.hasAny(["小说","假设","比如","别拆","不要拆","别加","不想","just talk","don't","fiction"]) &&
            q.hasAny(["拆成","拆解","拆一下","拆几步","拆小","列个清单","列一份清单","列成清单","列成待办","分成几步","break down","break it down","into steps","make a checklist"])
    }
    static func conversationOnly(_ raw:String)->Bool {
        let q=raw.speech
        let preference=q.match(#"(?:哪[个种件项条家边]|哪一个|哪儿|谁)(?:会|能|比较|相对)?更|(?:哪[个种件项条家边]|哪一个)(?:好|合适|靠谱|值得)|\bwhich\b.{0,30}\b(?:better|quieter|would|prefer|sounds|should)\b"#) != nil
        let history=q.hasAny(["以前","去年","上次","之前","历史","统计","查查","记录里","谁更常","谁更多","次数","最近","上个月","过去","last month","last year"])
        return (preference && !history) || PersonalReading.decline(q) || q.hasAny(["举例","比如说","假设","假如","如果我","如果明天","帮我写","替我写","写一段","翻译","润色","怎么说","怎么回复","编一个","编个","写故事","写小说","帮我想想","你觉得","为什么","帮我分析","怎么办","如何安排","怎么安排","怎么规划","有没有建议","推荐一下","想听听","要不要","我不打算","我不准备","没打算","不安排了","不用安排","先不安排","别帮我","没做完","还没做","还没完成","不想做","取消记录","just an example","what if","if i ","imagine ","translate","draft a","write a","should i","how do i","give me advice","not planning","didn't","not done","don't add","do not add","don't schedule"])
    }
    static func context(_ d:Dialogue)->String {
        if d.listening{return "listening"}
        if d.lookup != nil || d.topic=="report" {return "local report"}
        if d.pending != nil {return "task draft"}
        if d.queued != nil || d.review != nil {return "record draft"}
        if d.source != nil {return d.scope == .task ? "task":"local record"}
        return "conversation"
    }
}

struct SkillCommand:Equatable,Sendable {
    enum Kind:String,CaseIterable,Sendable {
        case task,move,finish,meetup,journal,wish,buy,learn,experience,place,garment,clip,application,trip,book,film,music
    }
    let kind:Kind
    let text:String
    let when:String
    let people:[String]
    init?(_ fields:[String:Any]){
        guard fields.keys.allSatisfy({["kind","text","when","people"].contains($0)}),
              let tag=fields["kind"] as? String,let type=Kind(rawValue:tag),
              let body=fields["text"] as? String,body.count<=240,!body.contains("\n"),
              !body.clean.isEmpty || type == .move || type == .finish,
              let date=(fields["when"] ?? "") as? String,date.count<=42,
              let names=(fields["people"] ?? [String]()) as? [String],names.count<=10,
              names.allSatisfy({!$0.clean.isEmpty && $0.count<=40}),type == .meetup || names.isEmpty,
              type != .finish || date.isEmpty else{return nil}
        kind=type;text=body.clean;when=date.clean;people=names
    }
    static var function:[String:Any] {
        let properties:[String:Any]=[
            "kind":["type":"string","enum":Kind.allCases.map(\.rawValue),"description":"Wishlist categories: buy for a physical product, learn for a skill, experience for an activity, wish only for an aspiration about who to become. These only save a wish. Use task for a future plan even if it involves friends. For a task omit people."] as [String:Any],
            "text":["type":"string","description":"Verbatim contiguous span of the permitted user message, no paraphrase. For a move or finish referring to the previous task, use empty string."],
            "when":["type":"string","description":"Exact date/time substring. No invented dates. Empty if unspecified."],
            "people":["type":"array","items":["type":"string"],"description":"Only when kind is meetup for a past event. Omit entirely for all other kinds. Names or masked tokens copied exactly from the current message."] as [String:Any]
        ]
        let entry:[String:Any]=["type":"object","properties":properties,"additionalProperties":false,"required":["kind","text"]]
        let actions:[String:Any]=["type":"array","items":entry,"minItems":1,"maxItems":4]
        let schema:[String:Any]=["type":"object","properties":["actions":actions],"required":["actions"],"additionalProperties":false]
        let f:[String:Any]=["name":"propose","description":"Propose one personal record or a batch of up to four explicit tasks for confirmation. Never perform a write. Use exact user spans. All titles must be copied from the current user turn OR, only for an explicit reference, the immediately preceding user turn. Keep the original language. Time can come from the current turn. No assistant text.","parameters":schema]
        return ["type":"function","function":f]
    }
    static func decode(_ data:[String:Any])->[SkillCommand]?{
        guard data.count==1,let rows=data["actions"] as? [[String:Any]],(1...4).contains(rows.count) else{return nil}
        let result=rows.compactMap(Self.init)
        guard result.count==rows.count,rows.count==1 || result.allSatisfy({$0.kind == .task}) else{return nil}
        return result
    }
}

extension MasterContext {
    // Reject partial, spliced or invented tokens. The caller selects one
    // eligible user source for the whole proposal before validating spans.
    func checkedSpan(_ part:String,source:String,masked:String)->String?{
        if part.isEmpty{return ""}
        guard masked.contains(part) else{return nil}
        let real=restore(part)
        guard !real.isEmpty,source.contains(real),!real.hasAny(["[[","]]"]),
              !part.hasAny(["[","]"]) || real != part else{return nil}
        if part.hasAny(["[","]"]) {
            let stripped=part.replacingOccurrences(of:#"\[\[[FN][a-fA-F0-9]{8}\]\]"#,with:"",options:.regularExpression)
            guard !stripped.hasAny(["[","]"]) else{return nil}
        }
        return real
    }
}

// Recover the user's *whole contiguous phrase* when the model has pulled
// the time out of the middle of a title. Unknown gaps or ambiguity fail shut.
extension MasterContext {
    func datedTitle(_ command:SkillCommand,source:String,masked:String,now:Date)->String? {
        guard command.kind == .task,!command.when.isEmpty,command.text.count>=4,
              let time=checkedSpan(command.when,source:source,masked:masked) else{return nil}
        let parsed=Moment(time,now:now)
        guard !parsed.invalid,parsed.date != nil || parsed.clock != nil,
              parsed.rest.clean.isEmpty else{return nil}
        let pair=masked.components(separatedBy:command.when)
        guard pair.count==2 else{return nil}
        let left=pair[0].dropPattern(#"(?:约好[了]?|定在|安排在|计划在|在|于| at| on)?\s*$"#)
        let right=pair[1].dropPattern(#"^\s*"#)
        let label=command.text
        var candidates=Set<String>()
        for i in 1..<label.count {
            let prefix=String(label.prefix(i)).clean,suffix=String(label.dropFirst(i)).clean
            guard !prefix.isEmpty,!suffix.isEmpty,left.hasSuffix(prefix),right.hasPrefix(suffix) else{continue}
            let span=String(pair[0].suffix(pair[0].count-left.count+prefix.count)) + command.when + String(pair[1].prefix(pair[1].count-right.count+suffix.count))
            if let original=checkedSpan(span,source:source,masked:masked) {candidates.insert(original)}
        }
        return candidates.count==1 ? candidates.first:nil
    }
}
