import Foundation

// No history is rebuilt from the database. Pairs exist only after successful
// cloud turns. Dropping the session discards aliases, messages and the deadline.
struct MasterContext {
    private var aliases=[String:String]()
    private var numbers=[String:String]()
    private var messages=[CloudMessage]()
    private var expires=Date.distantPast
    private var last:UUID?
    private var userSource:UUID?
    func previousUser(after reply:UUID?)->(UUID,String)? {
        guard last==reply,last != nil,expires>Date(),let id=userSource,
              let line=messages.last(where:{$0.role=="user"}) else{return nil}
        return (id,line.content)
    }
    func linked(_ reply:UUID?)->Bool {reply != nil && last==reply && expires>Date() && !messages.isEmpty}
    mutating func start(after id:UUID?) {
        if last != id || expires<Date(){self=MasterContext()}
    }
    // Only carry the existing masked exchange over a local draft edit or
    // confirmation. No new message, local value or lookup result is appended.
    mutating func advance(from previous:UUID?,to next:UUID) {
        guard let previous,last==previous,expires>Date() else{return}
        last=next;userSource=nil
    }
    mutating func retain(_ question:String,_ reply:String,id:UUID?,source:UUID?=nil) {
        let check=(Array(aliases.values)+Array(numbers.values)).reduce(reply){$0.replacingOccurrences(of:$1,with:"friend")}
        // A number in a model answer (e.g. “2 tasks”) must not erase the
        // user's preceding message. Keep only text already cleared for reuse.
        let safeReply=Self.allowed(check) ? reply:"[Reply omitted. No local action.]"
        messages=Array((messages+[CloudMessage("user",question),CloudMessage("assistant",safeReply)]).suffix(12))
        userSource=source;last=id;expires=Date().addingTimeInterval(900)
    }
    static func allowed(_ text:String)->Bool {
        let q=text.precomposedStringWithCompatibilityMapping.folding(options:[.caseInsensitive,.diacriticInsensitive,.widthInsensitive],locale:nil).lowercased()
        guard !q.clean.isEmpty,q.count<=1200,!PersonalReading.decline(q),
              !q.hasAny(["本地","别上传","不要上传","别联网","仅离线","local only","offline only","private","保密","秘密","隐私","密码","密钥","验证码","身份证","手机号","电话","住址","地址","护照","password","token","api key","secret","passport","sk-","@","http","www.","[[","<|","|>"]),
              !q.hasAny(["喘鸣","喘不上","胸闷","气短","夜醒","峰流速","胃部","肩颈","手抖","出汗","心慌","心跳","躯体化","头晕","缓解剂","缓解喷雾","吸入剂","wheez","breathless","shortness of breath","chest tight","reliever","inhaler","peak flow","shaking","palpitation","stomach","night waking","sweating","复查","体检","疫苗","过敏","发炎","肿瘤","心悸","胰岛素","牙科","精神科","躁郁","惊恐","情绪障碍","排卵","避孕","性行为","确诊","挂号","尿酸","皮疹","皮肤科","呼吸科","肠胃","腹泻","吐了","挂水","生理期","诊所","处方","验孕","化验","止痛","药物","抑郁症","adhd","ptsd","ocd","bipolar","diabet","insulin","migraine","antidepress","depress","dose","clinical","diagnos","medical","clinic","psychiat","trauma","就医","医院","医生","诊断","病","药","哮喘","血","身体","体重","体温","健康","医疗","门诊","问诊","复诊","体检","检查报告","治疗","咨询","心理","焦虑","抑郁","恐慌","创伤","失眠","睡眠","经期","例假","月经","怀孕","怀了","手术","过敏","发烧","发热","感染","感冒","咳","疼","痛","恶心","难受","不舒服","症状","呼吸","处方","心率","疗愈","自残","自杀","减脂","减肥","health","asthma","glucose","blood","hospital","doctor","medical","therapy","therapist","counsel","psych","anxi","depress","medication","meds","prescri","pill","dosage","symptom","diagnos","sick","pain","ache","fever","period","pregnan","insomnia","allerg","weight","suicid"]),
              !q.hasAny(["收款","花销","存了","年薪","月薪","还贷","分期","投资","流水","定金","订金","贷款","退税","缴费","订阅费","理赔","医保","利息","银行卡","账","钱","块","毛钱","收入","工资","薪","欠","借款","借了","贷款","报销","分摊","转给","开销","花费","花了","花掉","消费","预算","存款","支出","支付","信用卡","余额","财务","银行","理财","基金","股票","资产","交易","付款","付了","还款","房租","买了","费用","块钱","人民币","欧元","刀","¥","￥","$","€","£","finance","salary","income","spen","credit","expense","budget","bank","payment","paid","money","bill","debt","price","cost","cash","loan","balance","usd","cny","invest","rent ","dollar","purchase","bought","reimburs"]),
              q.range(of:#"[0-9]|[零一二三四五六七八九十百千万亿两][元圆]|[一二三四五六七八九十百]+[百千万亿]|[零一二三四五六七八九十]点[零一二三四五六七八九]"#,options:.regularExpression)==nil else{return false}
        return true
    }
    mutating func mask(_ text:String,names:[String])->String? {
        var text=text
        if !Self.allowed(text) {
            // Only replace standalone small time/count tokens, never arbitrary
            // strings of digits, decimals, account numbers or values with units.
            let pattern=#"(?<![0-9.])([0-9]{1,2})(?=点钟?|分钟|个(?:名字|建议|选项|步骤|点子|方案)|首歌|本书|天后|小时后|月[0-9]|号|日| ideas| options| steps| minutes)"#
            let safe=text.replacingOccurrences(of:pattern,with:"几",options:.regularExpression)
            guard Self.allowed(safe) else{return nil}
            if let regex=try? NSRegularExpression(pattern:pattern) {
                let source=text
                for match in regex.matches(in:source,range:NSRange(source.startIndex...,in:source)).reversed(){
                    guard let r=Range(match.range,in:source) else{return nil}
                    let number=String(source[r])
                    let code=numbers[number] ?? "[[N"+UUID().uuidString.prefix(8)+"]]"
                    numbers[number]=String(code)
                    text.replaceSubrange(r,with:code)
                }
            }else{return nil}
        }
        // Match only against the source text so a name like "F" cannot modify a token.
        let options:String.CompareOptions=[.caseInsensitive,.diacriticInsensitive,.widthInsensitive]
        var found=[(Range<String.Index>,String)]()
        for name in Set(names.map(\.clean)).filter({!$0.isEmpty}).sorted(by:{$0.count>$1.count}) {
            var start=text.startIndex
            while start<text.endIndex,let match=text.range(of:name,options:options,range:start..<text.endIndex) {
                guard match.upperBound>start else{return nil}
                start=match.upperBound
                if found.contains(where:{$0.0.overlaps(match)}){continue}
                if text[..<match.lowerBound].range(of:"[[",options:.backwards).map({!text[$0.upperBound..<match.lowerBound].contains("]]")}) == true {continue}
                let token=aliases[name] ?? "[[F"+UUID().uuidString.prefix(8)+"]]"
                aliases[name]=String(token)
                found.append((match,String(token)))
            }
        }
        var result="",position=text.startIndex
        for (match,token) in found.sorted(by:{$0.0.lowerBound<$1.0.lowerBound}) {
            result+=text[position..<match.lowerBound]+token
            position=match.upperBound
        }
        return result+text[position...]
    }
    func restore(_ text:String)->String {
        var result=text
        for (name,t) in aliases {result=result.replacingOccurrences(of:t,with:name)}
        for (n,t) in numbers {result=result.replacingOccurrences(of:t,with:n)}
        if let i=result.range(of:"[[")?.lowerBound {return String(result[..<i]).clean}
        if result.hasSuffix("["){result.removeLast()}
        return result.clean
    }
    func request(_ masked:String,en:Bool,listen:Bool,context:String="conversation",talkOnly:Bool=false,canWrite:Bool=true)->CloudRequest {
        let policy=SkillPolicy(mode:context,canWrite:canWrite,talkOnly:talkOnly || listen)
        let guide=policy.guide(en:en,listen:listen)
        return CloudRequest(mode:.chat,messages:[CloudMessage("system",guide)]+messages+[CloudMessage("user",masked)],toolsAllowed:!policy.talkOnly,writesAllowed:canWrite)
    }
}

extension Store {
    var remoteEnabled:Bool {book.cloudOptIn==true && book.modelOff==false}
    func enableCloud(_ enabled:Bool) {
        if !enabled {manageModel(false)}
        var copy=book
        copy.cloudOptIn=enabled;copy.modelOff = !enabled
        cloudContext=MasterContext()
        book=copy
    }
    var privateNames:[String] {
        var result=[book.name]
        if atlasPeople.contains("Lin"){result.append("小林")}
        for row in book.entries {
            result.append(contentsOf:row.attendees)
            if let peer=row.file?.peer,!peer.isEmpty {result.append(peer)}
            if row.kind == .birthday {result.append(row.text)}
        }
        return result
    }
    func runLocal(_ tool:CloudResult,raw:String,dialogue initial:Dialogue,origin:UUID,masked:String?=nil,session:MasterContext=MasterContext()) {
        var d=initial
        guard !d.listening else{offline(raw,d);return}
        switch tool {
        case .plan(let op):
            applyPlanOperation(op,to:initial,raw:raw,masked:masked ?? raw,session:session,origin:origin)
        case .outline(let steps):
            guard SkillPolicy.wantsOutline(raw),!d.listening,book.automaticFiling != false,lastLine?.id==origin,
                  item(origin)?.receipt==nil,item(origin)?.text==raw else{offline(raw,d);return}
            let moment=Moment(raw,now:now)
            let day=moment.date.flatMap{dayStart($0)>=dayStart(now) ? $0:nil}
            guard steps.allSatisfy({step in
                let pattern=#"\[\[[FN][A-Za-z0-9]{8}\]\]"#
                guard let re=try? NSRegularExpression(pattern:pattern) else{return false}
                let tokens=re.matches(in:step,range:NSRange(step.startIndex...,in:step)).compactMap{Range($0.range,in:step)}
                return tokens.allSatisfy{(masked ?? raw).contains(String(step[$0]))}
            }) else{retryReply(d);return}
            let list=steps.map{session.restore($0)}
            guard list.allSatisfy({!$0.isEmpty && !$0.contains("[[") && Moment($0,now:now).date==nil && Moment($0,now:now).clock==nil}) else{retryReply(d);return}
            let rows=list.map{Item(kind:.task,text:$0,mine:true,link:origin,planned:day,unscheduled:day==nil)}
            reviewFiling(rows,origin:origin,cn:"可以从第一步开始。想留下哪几件？",english:"I’d start with the first one. Which steps should we keep?")
        case .propose(let commands):
            prepareSkills(commands,raw:raw,masked:masked ?? raw,session:session,initial:d,origin:origin)
        case .lookup(let query):
            guard var p=query.plan() else{
                respond("这次想查哪一类记录？","Which records should I look up?",d);return
            }
            p.person=atlasName(raw.speech) ?? ""
            if !p.person.isEmpty && p.group == .person && p.gapDays==nil {p.group=nil}
            presentLookup(p,for:origin)
        case .today:
            let rows=open.filter{!$0.hidden && !$0.confidential}
            let text=rows.prefix(5).map{$0.display(en)}.joined(separator:"\n")
            respond(text.isEmpty ? "今天没有可显示的待办。":text,text.isEmpty ? "No visible tasks for today.":text,d,buttons:["plan"])
        case .company:
            suggestCompany(&d)
        case .review(let answer):
            guard book.automaticFiling != false,let row=PersonalReading.suggested(answer,line:raw),
                  item(origin)?.receipt==nil,thread.review==nil else{offline(raw,d);return}
            d.review=FilingReview(origin:origin,rows:[row],allowChange:true)
            d.topic="filing";d.filingOrigin=origin
            respond("收进「\(row.kind.title(false))」吗？","Save to \(row.kind.title(true))?",d,buttons:["yes","no"])
        case .text:break
        }
    }
}
