import Foundation

// Only exact user spans can become entries. Inference can suggest a shelf but
// cannot produce an amount, person, date, action, or automatic write.
enum PersonalReading {
    static func decline(_ q:String)->Bool {
        q.hasAny(["别记","不要记","不用记","别存","不要存","不要收录","别收录","不用存","不记录","不想记","仅聊天","只想说说","只是举例","just listen","don't save","do not save","don't log","don't record","just chatting"])
    }
    static func candidate(_ line:String)->Bool {
        let q=line.speech
        return (3...320).contains(q.count) && !decline(q) &&
            !line.hasAny(["?","？","“","”","「","」","\"","://","\n","<|","|>"]) &&
            !q.hasAny(["如果","假如","假设","比如","举例","写个故事","小说","翻译","他问","她说","他说","听说","据说","本来","差点","好像","可能","大概","也许","记不清","没有","没花","没去","没跑","不要","不想","不确定","没打算","打算花","预算","纠正","改成","撤销","改到","多少钱","多少次","怎么","是不是","要不要","吗","谁说","听我说","what if","maybe","suppose","example","story","fiction","translate","didn't","did not","won't","not sure","might ","could ","would ","should ","don't "," she "," he "])
    }
    static func clauses(_ raw:String)->[String] {
        raw.replacingOccurrences(of:#"(?<!\d)[,.]|[,.](?!\d)|[，。！!；;]"#,with:"\n",options:.regularExpression)
            .components(separatedBy:"\n").map{$0.clean}.filter{!$0.isEmpty}
    }
    static func mood(_ text:String)->Bool {
        text.match(#"^(?:但是|不过|而且|真的|然后|所以|现在|今天|昨天|刚才|今晚|我|这会儿|聊得|玩得|觉得|感觉|心情|特别|超级|非常|有点|挺|很|好|太|超|真|还|蛮|巨)*(?:开心|快乐|难过|不开心|焦虑|幸福|兴奋|烦躁|低落|沮丧|平静|放松|满足|失落|委屈|紧张|伤心|崩溃|心情(?:很好|好好|不错|超好|真好|很差|很糟|糟糕|好差|不太好|不太行|不好|一般|好极了))(?:极了|得很|死了|到爆|啊|呀|啦|了|哇|哈哈|哦|诶|耶|～)*$"#) != nil ||
        text.match(#"^(?:and |but )?(?:i feel|i am|i'm|i felt|i was|feeling) (?:so |very |really |quite )?(?:happy|sad|anxious|excited|calm|relaxed|upset|stressed)(?: today)?$"#) != nil
    }
    static func signals(_ line:String)->[String] {
        let q=line.speech
        let cues:[(String,[String])]=[
            ("D",["第一次","头一次","头一回","有生以来","my first","first time"]),
            ("B",["下次","才发现","发现了","踩坑","教训","再也","以后一定","以后记得","要带","next time","i learned","lesson"]),
            ("A",["心情","心里","情绪","失落","幸福","好累","心酸","委屈","烦躁","焦虑","松了口气","不安","心慌","低落","提不起","难受","开心","兴奋","高兴","难过","放松","踏实","紧张","快乐","好烦","mood","i feel","i felt","happy","sad","anxious","relieved","overwhelmed"]),
            ("C",["喜欢上","迷上","着迷","收藏","审美","灵感","风格","配色","穿搭","好看","inspiration","obsessed","aesthetic","style"]),
            ("E",["有一天","希望","好想","梦想","想拥有","想试试","i wish","i dream","i hope","one day"])
        ]
        return cues.compactMap{q.hasAny($0.1) ? $0.0:nil}
    }
    static func suggested(_ answer:String,line:String)->Item? {
        guard candidate(line),let key=["A":"mood","B":"lesson","C":"board","D":"first","E":"dream"][answer.clean] else{return nil}
        let t=Desk.named(key)
        return Item(kind:t.kind,text:line,mine:true,file:Detail(desk:key),restricted:true)
    }
}
extension Store {
    func considerReading(_ raw:String,origin:UUID) {
        guard book.automaticFiling != false,!thread.listening,PersonalReading.candidate(raw),
              raw.count>=6,raw.speech.hasAny(["我","这阵子","最近","下次","原来","才发现","第一次","i ","i'm","my ","next time"]),
              let source=item(origin),source.mine,source.text==raw,!source.confidential,
              source.receipt==nil,thread.lastMessage==origin,thread.lastReply==lastLine?.id,
              thread.review==nil,thread.pending==nil,thread.queued==nil,
              thread.choices?.isEmpty==true || thread.choices==["diary","task"] else{return}
        let signals=PersonalReading.signals(raw)
        guard !signals.isEmpty else{return}
        if signals.count==1 {offerReading(signals[0],raw:raw,origin:origin)}
    }
    private func offerReading(_ answer:String,raw:String,origin:UUID) {
        guard inUse,!storageFailed,book.automaticFiling != false,thread.lastMessage==origin,
              thread.lastReply==lastLine?.id,waitingFor==nil,panel==nil,tab==0,
              item(origin)?.receipt==nil,let row=PersonalReading.suggested(answer,line:raw) else{return}
        var d=thread
        d.review=FilingReview(origin:origin,rows:[row],allowChange:true);d.choices=["yes","no"]
        thread=d
    }
    // The previous entry must still be the one in view. A correction never
    // creates a second charge or changes an outstanding split payment.
    func followFiling(_ raw:String,dialogue d:Dialogue)->Bool {
        guard !raw.hasAny(["?","？"]),let m=item(d.source),!m.hidden,d.topic=="record",
              d.undo?.saved==m else{return false}
        if m.kind == .expense,m.paid==nil,
           let a=raw.match(#"^(?:不对[，, ]*|刚才那笔|上笔|上一笔|这笔|刚才|其实|是|改成|应该是|actually[ ,]+|make that )(?:(?:是|应该是|改成|改为|金额|花了)\s*)?[¥￥]?\s*(\d{1,9}(?:\.\d{1,2})?)\s*(?:块钱|块|元)?[。.!！]?$"#),
           let cents=validPrice(a[1]),cents>0,cents != m.cents {
            var changed=m
            changed.cents=cents
            var next=d;next.queued=changed;next.filingOrigin=d.lastMessage;next.topic="priceFix"
            if let id=d.lastMessage {update(id){$0.restricted=true}}
            respond("「\(m.text)」改成 ¥\(money(cents))？","Change \(m.text) to ¥\(money(cents))?",next,buttons:["yes","no"])
            return true
        }
        if m.visitState == .met, let a=raw.match(#"^(?:这顿|那顿|我们这次|那次|这次|刚才|后来)?(?:我)?(?:一共)?(?:花了|付了|i spent |i paid )\s*[¥￥]?\s*(\d{1,9}(?:\.\d{1,2})?)\s*(?:块钱|块|元)?[。.!！]?$"#),
           let cents=validPrice(a[1]),cents>0, !related(m).contains(where:{$0.kind == .expense}){
            let cost=Item(kind:.expense,text:m.text,date:m.date,mine:true,person:m.person,cents:cents,file:Detail(desk:"expense"),restricted:true,tied:[m.id])
            var next=d;next.queued=cost;next.filingOrigin=d.lastMessage;next.topic="visitBill"
            if let id=d.lastMessage {update(id){$0.restricted=true}}
            respond("¥\(money(cents))，算在和\(m.person)那次见面里？","Link ¥\(money(cents)) to the meetup with \(m.person)?",next,buttons:["yes","no"])
            return true
        }
        return false
    }
    // Strongly worded events work even with the model switched off.
    func readStatement(_ raw:String,origin:UUID)->Bool{
        guard !raw.hasPrefix("第一次 "),PersonalReading.candidate(raw) else{return false}
        let chunks=PersonalReading.clauses(raw)
        guard (1...7).contains(chunks.count) else{return false}
        var day=now,entries=[Item](),review=false
        for part in chunks {
            let q=part.speech
            if q.hasAny(["昨天","昨晚","yesterday","last night"]) {day=shiftDay(now,-1)}
            if q.hasAny(["今天","今日","刚才","今晚","today","just "]) {day=now}
            let body=part.dropPattern(#"^(?:今天|昨天|昨晚|今晚|刚才|刚刚|刚|早上|上午|中午|下午|晚上|我|又|还|然后|后来|顺便|而且|不过|终于|today |yesterday |last night |just |and )+"#)
            if PersonalReading.mood(part){
                entries.append(Item(kind:.mood,text:part,date:day,mine:true,file:Detail(desk:"mood"),restricted:true))
                continue
            }
            if let v=body.match(#"^((?:跑步|跑|散步|走路|走|健身|运动|游泳|游|骑车|骑行|骑|练瑜伽|跳绳|爬山|打球|练了腿|力量训练|做了瑜伽)(?:了|完了|了个)?\s*\d{1,4}(?:\.\d{1,2})?\s*(?:公里|千米|米|分钟|小时|km|步|圈|个)|(?:i )?(?:ran|walked|cycled|swam|worked out for) \d{1,4}(?:\.\d{1,2})? ?(?:km|miles?|minutes?|hours?))(?:啦|了| today| yesterday)?$"#){
                entries.append(Item(kind:.care,text:v[1],date:day,mine:true,file:Detail(desk:"activity"),restricted:true))
                continue
            }
            if let v=body.match(#"^(?:只|才|一共)?(?:睡了|睡够了|(?:i )?slept )\s*(\d{1,2}(?:\.\d{1,2})?)\s*(?:个?小时|h|hours?)(?:了| last night)?$"#),let hours=Double(v[1]),hours>0,hours<=24{
                entries.append(Item(kind:.care,text:part,date:day,mine:true,file:Detail(desk:"sleep"),restricted:true))
                continue
            }
            if let visit=entries.last,visit.visitState == .met,sameDay(day,visit.date),
               let paid=body.match(#"^(?:一共|总共)?(?:花了|付了|i spent |i paid )\s*[¥￥]?\s*(\d{1,9}(?:\.\d{1,2})?)\s*(?:元|块|块钱)?$"#),
               let cents=validPrice(paid[1]),cents>0{
                entries.append(Item(kind:.expense,text:visit.text,date:day,mine:true,person:visit.person,cents:cents,file:Detail(desk:"expense"),restricted:true))
                continue
            }
            if chunks.count==1,part.speech.hasAny(["今天","昨天","刚才","刚刚","午饭","我","i paid","i spent"]),
               let v=body.match(#"^(?:花了|付了|i paid |i spent )\s*[¥￥]?(\d{1,9}(?:\.\d{1,2})?)\s*(?:块钱|块|元)?$"#),
               let cents=validPrice(v[1]),cents>0 {
                entries.append(Item(kind:.expense,text:tr("消费","Purchase"),date:day,mine:true,cents:cents,file:Detail(desk:"expense"),restricted:true))
                continue
            }
            if let m=plainPurchase(body,on:day) {entries.append(m);continue}
            if let v=body.match(#"^(?:帮我|给我|请)?(?:添加一?个?待办|记个待办|加个待办|新建待办|待办[：:]|add (?:a )?task[: ]+|todo:)\s*[：:]?\s*(.+)$"#){
                let moment=Moment(v[1],now:now)
                guard !moment.invalid,!moment.rest.clean.isEmpty,(moment.date ?? now)>=dayStart(now),
                      !v[1].speech.hasAny(["下个月","下月","明年","下个","next ","月底","提醒"]) else{return false}
                entries.append(Item(kind:.task,text:moment.rest.clean,time:moment.clock ?? "",mine:true,planned:moment.date ?? now))
                continue
            }
            if chunks.count>1,let plan=spokenPlan(part,at:now,origin:origin),plan.day != nil {
                entries.append(Item(kind:.task,text:plan.title,time:plan.time,mine:true,planned:plan.day))
                review=true;continue
            }
            if let v=body.match(#"^(?:最近|这阵子|突然|一直|有点|好|真的|特别|我|很|超级)+(想去|想买|想学|想体验)([^，。？！,!?]{1,28}?)(?:啊|呀|啦|呢|了|诶)*$"#),
               let key=["想去":"go","想买":"buy","想学":"learn","想体验":"try"][v[1]] {
                let t=Desk.named(key)
                entries.append(Item(kind:t.kind,text:v[2],mine:true,file:Detail(desk:key)))
                review=true;continue
            }
            if let v=body.match(#"^(?:第一次|人生第一次|for the first time )(.{2,64})$"#) {
                entries.append(Item(kind:.pages,text:v[1],date:day,mine:true,file:Detail(desk:"first")))
                review=true;continue
            }
            if let v=body.match(#"^(?:和|跟|与)([^，,。&、和跟\s]{1,10}?)(?:一起)?((?:去)?(?:吃了|喝了|看了|逛了|去了|见了|聊了|见面).{1,30})$"#),chunks.count>1,
               !v[1].hasAny(["他们","大家","朋友们"]){
                let name=canon(v[1])
                if previousPlan(name) != nil || entries.contains(where:{$0.visitState != nil}) {return false}
                entries.append(Item(kind:.people,text:v[2],date:day,mine:true,person:name,stage:2,file:Detail(desk:"visit")))
                review=true;continue
            }
            // A trip down memory lane can suggest a destination, not a fabricated visit.
            if entries.count==1,entries[0].file?.desk=="go" {continue}
            return false
        }
        guard !entries.isEmpty,entries.count<=4 else{return false}
        if let visit=entries.first(where:{$0.visitState == .met}){
            for i in entries.indices where [.expense,.mood].contains(entries[i].kind) && sameDay(entries[i].date,visit.date) {
                entries[i].tied=[visit.id]
                if entries[i].kind == .expense {entries[i].person=visit.person}
            }
        }
        if review {
            let list=entries.map{r in
                if let cost=r.cents {return "¥"+money(cost)}
                return (r.person.isEmpty ? "":r.person+" ")+r.text.brief(28)
            }
            let cn=entries.count==1 && entries[0].file?.desk=="go" ? "想把「\(list[0])」留在想去的地方吗？":list.joined(separator:"、")+"，这样记？"
            reviewFiling(entries,origin:origin,cn:cn,english:"Save "+list.joined(separator:", ")+"?")
        }else{
            commitFiling(entries,origin:origin)
        }
        return true
    }
    private func plainPurchase(_ body:String,on day:Date)->Item? {
        let cn=body.match(#"^(午饭|晚饭|早饭|晚餐|午餐|早餐|外卖|日料|咖啡|买咖啡|买了?一?杯咖啡|买了?一?杯奶茶|奶茶|打车|打车回家|地铁|买菜|停车|电影票|吃饭|夜宵|水果|超市|快递|买书|房租|水费|电费|话费)(?:一共|总共|又)?(?:花了|用了|付了|花掉了|消费了)\s*[¥￥]?(\d{1,9}(?:\.\d{1,2})?)\s*(?:元|块钱|块|人民币)?(?:了|啊|啦)?$"#)
        let other=body.match(#"^(?:花了|付了|i spent |i paid )\s*[¥￥]?(\d{1,9}(?:\.\d{1,2})?)\s*(?:元|块钱|块|人民币)?(?:买了|买|吃了|喝了|坐了|打了|on |for )([^\d，。！？,!?:]{1,24})$"#)
        guard let p=cn ?? other,let amount=validPrice(cn==nil ? p[1]:p[2]),amount>0 else{return nil}
        let label=(cn==nil ? p[2]:p[1]).clean
        guard !label.isEmpty,!label.speech.hasAny(["分摊","平分","aa","小时","分钟","别人","$"," dollars","元","借","还钱","天","次","多久","怎么","没","不","？","多少"]) else{return nil}
        return Item(kind:.expense,text:label,date:day,mine:true,cents:amount,file:Detail(desk:"expense"),restricted:true)
    }
}
