import Foundation

extension Store {
    // A model never selects database ids. Bind every field to one verified
    // user message. An explicit follow-up may refine when to do it.
    func prepareSkills(_ commands:[SkillCommand],raw:String,masked:String,session:MasterContext,initial:Dialogue,origin:UUID){
        var d=initial
        func clarify(){
            respond("你想记下的是哪一段？我先不动原来的记录。","Which part did you want to save? I’ve left your records alone.",d)
        }
        guard inUse,!storageFailed,book.automaticFiling != false,!d.listening,
              !SkillPolicy.conversationOnly(raw),let line=item(origin),line.mine,line.text==raw,line.receipt==nil,
              lastLine?.id==origin,(1...4).contains(commands.count) else{return clarify()}
        var source=raw,sourceMask=masked,anchor=now
        func title(_ command:SkillCommand,in line:String,mask:String)->String? {
            if let exact=session.checkedSpan(command.text,source:line,masked:mask){return exact}
            guard command.kind == .task else{return nil}
            return session.datedTitle(command,source:line,masked:mask,now:now)
        }
        let needsSource=commands.contains{!$0.text.isEmpty && title($0,in:raw,mask:masked)==nil}
        // A freshly supplied schedule can bind a cross-language choice.
        // Still require a literal title and a locally parsed date/time in
        // verified user turns. Neither signal authorizes an actual write.
        let datedChoice=commands.count==1 && commands.allSatisfy{cmd in
            guard cmd.kind == .task,!cmd.when.isEmpty,!SkillPolicy.creative(raw),
                  let words=session.checkedSpan(cmd.when,source:raw,masked:masked) else{return false}
            let m=Moment(words,now:now)
            return !m.invalid && (m.date != nil || m.clock != nil)
        }
        if needsSource,(SkillPolicy.explicitAction(raw) || datedChoice),commands.allSatisfy({![.move,.finish,.meetup].contains($0.kind)}) {
            guard let (key,priorMask)=session.previousUser(after:d.lastReply),
                  let prior=item(key),prior.id != origin,prior.mine,prior.kind == .chat,
                  !prior.hidden,!prior.confidential,prior.receipt==nil,prior.link==nil,
                  session.restore(priorMask)==prior.text,Date().timeIntervalSince(prior.date)<900,
                  !SkillPolicy.creative(prior.text),!PersonalReading.decline(prior.text.speech),
                  !prior.text.speech.replacingOccurrences(of:"要不要",with:"").hasAny(["不打算","不去","别加","不要","不用","取消","完成了","做完了","already","cancel"]),
                  PlanLanguage.count(raw.speech).map({$0==commands.count}) ?? true else{return clarify()}
            source=prior.text;sourceMask=priorMask;anchor=prior.date
        }
        func span(_ text:String)->String?{session.checkedSpan(text,source:source,masked:sourceMask)}
        var batch=[Item]()
        for command in commands {
            if command.kind != .move && command.kind != .finish && SkillPolicy.isPlaceholder(command.text) {return clarify()}
            let currentTime=session.checkedSpan(command.when,source:raw,masked:masked)
            guard let text=title(command,in:source,mask:sourceMask),let stamp=currentTime ?? span(command.when) else{return clarify()}
            let follow=Moment(raw,now:now)
            let useNew=source != raw && command.kind == .task && (follow.date != nil || follow.clock != nil)
            let moment=useNew ? follow:Moment(stamp.isEmpty && commands.count==1 ? source:stamp,now:anchor)
            if moment.invalid || (!stamp.isEmpty && moment.date==nil && moment.clock==nil) {
                respond("时间我没读准。具体是哪天、几点？","Which day and time did you mean?",d)
                return
            }
            let day=moment.date ?? now
            let clock=moment.clock ?? ""
            if commands.count>1 && command.kind != .task {return clarify()}
            switch command.kind {
            case .task:
                guard dayStart(day)>=dayStart(now),!source.speech.hasAny(["已经做完","已经完成","已结束","已经吃完","昨天","刚才","yesterday","already done"]),
                      MeetupWords.past(source)==nil,!text.isEmpty else{return clarify()}
                let reminder=source.speech.hasAny(["提醒我","remind me"])
                if commands.count==1 {
                    propose(Proposal(title:text,day:day,time:clock,origin:origin,remind:reminder),d)
                    return
                }
                guard !reminder else{
                    respond("我能一起记进待办，不能保证到点通知。想先安排哪一件？","I can save tasks but can’t promise timed alerts. Which one first?",d);return
                }
                batch.append(Item(kind:.task,text:text,time:clock,mine:true,planned:day))
            case .move,.finish:
                let finish=command.kind == .finish
                let pool=tasks.filter{!$0.done && !$0.hidden && active($0.track)}
                var found=pool.filter{m in !text.isEmpty && (m.text.folded.contains(text.folded) || m.display(en).folded.contains(text.folded))}
                if text.isEmpty || ["它","这件事","这个","刚才那个","it","that one"].contains(text.folded) {
                    found=pool.filter{$0.id==d.source}
                }
                guard found.count==1,let chosen=found.first else{
                    d.topic="choose";d.matches=found.map(\.id);d.query=finish ? "finish":"move"
                    d.day=moment.date;d.person=moment.clock
                    let list=found.prefix(4).map{$0.display(en).brief(32)}.joined(separator:"\n")
                    respond(list.isEmpty ? "这件待办叫什么？":"你说的是哪一件？\n"+list,list.isEmpty ? "What’s the task called?":"Which one?\n"+list,d);return
                }
                if !finish && stamp.isEmpty {
                    d.source=chosen.id;d.topic="when";d.query="move";d.matches=[chosen.id]
                    respond("「\(chosen.text)」改到什么时候？","When should I move “\(chosen.display(true))” to?",d)
                    return
                }
                guard finish || dayStart(day)>=dayStart(now) else{return clarify()}
                propose(Proposal(item:chosen.id,title:chosen.display(en),day:moment.date ?? chosen.day ?? now,time:moment.clock ?? chosen.time,track:chosen.track,origin:origin,done:finish ? true:nil,original:chosen),d)
                return
            case .meetup:
                guard dayStart(day)<=dayStart(now),!raw.speech.hasAny(["明天","打算","准备","想约","tomorrow","next week","will meet"]) else{return clarify()}
                let names=command.people.compactMap(span)
                guard names.count==command.people.count else{return clarify()}
                let visit=Item(kind:.people,text:text,date:day,time:clock,mine:true,stage:2,file:Detail(desk:"visit"))
                let actual=names.filter{!MeetupWords.unspecified($0)}
                update(origin){$0.restricted=true}
                guard !actual.isEmpty,let people=guestList(actual.joined(separator:"、"),allowSingle:true) else{askGuests(visit,d);return}
                offerVisit(visit,people,d,confirmed:false);return
            default:
                let shelf:[SkillCommand.Kind:String]=[.place:"go",.garment:"closet",.wish:"dream",.buy:"buy",.learn:"learn",.experience:"try",.clip:"board",.trip:"trip",.book:"reading",.film:"film",.music:"music",.journal:"journal"]
                var row:Item
                if command.kind == .application {
                    row=Item(kind:.application,text:text,date:now,mine:true,stage:0)
                }else{
                    guard let key=shelf[command.kind] else{return clarify()}
                    let type=Desk.named(key)
                    row=Item(kind:type.kind,text:text,date:day,mine:true,file:Detail(desk:key))
                    if key=="closet" {row.file?.clothingSlot=Item.slotFor(text)}
                    if key=="trip" {row.date=now;row.due=moment.date}
                    if key=="journal" {row.restricted=true}
                }
                if let existing=similarRecord(row) {d.source=existing.id;respond("已经有这条了。","Already saved.",d,buttons:["read"],reference:existing.id);return}
                saveFromChat(row,d,ask:true);return
            }
        }
        if !batch.isEmpty {offerBatch(batch,origin:origin)}
    }

    func offerBatch(_ rows:[Item],origin:UUID){
        var seen=Set<String>()
        let unique=rows.filter{seen.insert($0.text.folded+"@"+ymd($0.day ?? now)+$0.time).inserted}
        guard !unique.isEmpty else{return}
        reviewFiling(unique,origin:origin,cn:"这几件一起放进待办？",english:"Add these to your list?")
    }

    // Compact edits take precedence over classifying the follow-up as a new record.
    func reviseDraft(_ raw:String,_ d:inout Dialogue)->Bool {
        if var p=d.pending,p.kind == .task,p.item==nil,
           let match=raw.match(#"^(?:标题改成|改名叫|改名为|叫它|任务改成|rename (?:it )?to |call it )\s*(.{1,80})$"#){
            p.title=match[1].clean
            guard !p.title.isEmpty else{return false}
            propose(p,d);return true
        }
        if var m=d.queued,m.kind == .expense,d.topic=="captureReview",m.paid==nil,
           let amount=raw.match(#"^(?:不对[，, ]*|改成|改为|是|金额是|actually |make that )\s*[¥￥]?(\d{1,9}(?:\.\d{1,2})?)\s*(?:元|块)?[。！!]*$"#),
           let cents=validPrice(amount[1]),cents>0 {
            m.cents=cents
            if let id=d.lastMessage{update(id){$0.restricted=true}}
            saveFromChat(m,d,ask:true);return true
        }
        if var review=d.review,review.rows.count>1,review.rows.allSatisfy({$0.kind == .task}),
           let part=raw.match(#"^第([一二三四1234])(?:个|件|条)(.+)$"#),
           let n=Moment.number(part[1]),review.rows.indices.contains(n-1) {
            var m=review.rows[n-1]
            if part[2].hasAny(["算了","不用","去掉","别加","不记","不要","删除"]){
                if !review.skipped.contains(m.id){review.skipped.append(m.id)}
            }else{
                let change=Moment(part[2],now:now)
                guard !change.invalid,change.clock != nil || change.date != nil else{return false}
                m.time=change.clock ?? m.time;m.planned=change.date ?? m.planned ?? now;m.unscheduled=false;review.rows[n-1]=m
            }
            d.review=review
            respond("这样排呢？","How about this?",d,buttons:["yes","no"]);return true
        }
        return false
    }

    func localBatch(_ raw:String,origin:UUID)->Bool{
        let parts=PersonalReading.clauses(raw)
        guard (2...4).contains(parts.count),!SkillPolicy.conversationOnly(raw),
              !raw.hasAny(["？","?","提醒我","可能","也许","不一定","打算不","别","他说","她说","假如","要不要","我没","昨天","刚才","举例"]) else{return false}
        var rows=[Item]()
        for part in parts {
            let m=Moment(part,now:now)
            guard !m.invalid,let day=m.date,dayStart(day)>=dayStart(now),MeetupWords.past(part)==nil else{return false}
            let title=m.rest.dropPattern(#"^(?:我要|我得|我会|我|要|还要|得|记得|然后|再|需要|打算|计划|帮我|待办|安排|请|[，, ])+"#).clean
            guard !title.isEmpty,title.count<=80,!title.hasAny(["了","好累","好忙","不想","不去","好像","天气","花了","已经"]) else{return false}
            rows.append(Item(kind:.task,text:title,time:m.clock ?? "",mine:true,planned:day))
        }
        offerBatch(rows,origin:origin);return true
    }
}
