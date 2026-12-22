import SwiftUI

private func atlasTerm(_ term:String,_ en:Bool)->String{
    guard en else{return term}
    return ["旅行":"Travel","餐饮":"Dining","交通":"Transport","购物":"Shopping","礼物":"Gifts","娱乐":"Entertainment","咖啡":"Coffee"][term] ?? term
}

extension Store {
    func stopAtlasThinking() {
        atlasThinking?.cancel();atlasThinking=nil
        if atlasConversation.loading{atlasConversation.loading=false}
    }
    func resetAtlasQuestion(){
        stopAtlasThinking()
        atlasConversation=AtlasConversation();atlasSearch=""
    }
    func showAtlas(_ plan:AtlasPlan,_ text:String) {
        stopAtlasThinking()
        var c=atlasConversation
        c.clearFeedback()
        let turn=AtlasTurn(question:text,plan:plan)
        if c.current != turn {c.turns.append(turn)}
        c.turns=Array(c.turns.suffix(32))
        atlasSearch="";atlasConversation=c
    }
    func undoAtlas(){
        stopAtlasThinking()
        var c=atlasConversation
        if c.pending.isEmpty && !c.turns.isEmpty {c.turns.removeLast()}
        c.clearFeedback()
        atlasSearch="";atlasConversation=c
    }
    func askAtlas(_ text:String,chosen:String?=nil,allowModel:Bool=true) {
        let raw=text.clean
        guard !raw.isEmpty else{return}
        stopAtlasThinking()
        let base=atlasConversation.current?.plan
        var c=atlasConversation;c.clearFeedback()
        switch readAtlas(raw,previous:base,chosen:chosen) {
        case .plan(let plan):showAtlas(plan,raw)
        case .choose(let names):
            c.clarify=names.isEmpty ? atlasPeople:names
            c.notice=c.clarify.isEmpty ? tr("没有找到对应的人物","No matching person"):tr("你指的是谁？","Who did you mean?")
            c.pending=raw;atlasConversation=c;atlasSearch=""
        case .unsupported:
            c.pending=raw
            let fallback=tr("还不能准确统计这个问题","I can’t calculate that reliably yet")
            c.notice=fallback
            atlasConversation=c;atlasSearch=""
            guard allowModel,remoteEnabled,Date()>=modelRestUntil,raw.count<=300 else{return}
            // Send just the masked question and the public query vocabulary.
            var context=MasterContext()
            guard let question=context.mask(raw,names:privateNames) else{return}
            let request=CloudRequest(mode:.atlas,messages:[CloudMessage("system",AtlasClassifier.prompt),
                                                        CloudMessage("user",question)],toolsAllowed:false)
            let service=provider,space=personal
            atlasConversation.loading=true
            atlasThinking=Task{[weak self] in
                let answer:String?
                if case let .text(code)?=try? await service.reply(request,personal:space,progress:{_ in}),
                   code.count==1 {answer=code} else{answer=nil}
                guard let self,!Task.isCancelled,self.atlasConversation.pending==raw else{return}
                var state=self.atlasConversation
                state.loading=false
                if let answer,let candidate=self.atlasSuggestion(answer,original:raw,base:base){
                    state.suggestion=candidate
                    state.notice=self.tr("是想查这个吗？","Did you mean this?")
                }
                self.atlasConversation=state;self.atlasThinking=nil
            }
        }
    }
    func atlasSuggestion(_ reply:String,original:String,base:AtlasPlan?)->String? {
        let v=original.speech
        guard !v.hasAny(["为什么","删除","原因","预测","修改","why ","delete ","predict","update "]) else{return nil}
        var code=reply.speech.uppercased()
        if code=="U" && v.hasAny(["谁","哪个","哪位","who","which friend"]){code="A"}
        if code=="P" && !v.hasAny(["实付","垫付","我付","paid","fronted"]){code="D"}
        guard let pair=AtlasClassifier.replies.first(where:{$0.0==code}) else{return nil}
        let target=original.contains(where:{!$0.isASCII && $0.isLetter}) ? pair.1:pair.2
        var parts=[String]()
        if let range=AtlasWindow.parse(v,now:now){parts.append(range.title(en))}
        if let name=atlasName(v){parts.append(name)}
        parts.append(target)
        if v.hasAny(["旅行","出游","旅游","travel","trip"]){
            parts.append(v.hasAny(["去掉","不算","排除","without","exclude","except"]) ? tr("不算旅行","exclude travel"):tr("旅行","travel"))
        }
        let candidate=parts.joined(separator:" ")
        return validRewrite(candidate,original:original,base:base)
    }
    func validRewrite(_ output:String,original:String,base:AtlasPlan?)->String?{
        let line=output.clean
        guard (2...100).contains(line.count),line.speech != original.speech,!line.hasAny(["<",">","\n","¥","→","删除","修改","：",":"]) else{return nil}
        if let source=AtlasWindow.parse(original.speech,now:now),source != AtlasWindow.parse(line.speech,now:now){return nil}
        if atlasName(line.speech) != atlasName(original.speech){return nil}
        if original.speech.hasAny(["不算","除去","排除","except","without"]) && !line.speech.hasAny(["不算","排除","去掉","except","without","exclude"]){return nil}
        guard case .plan = readAtlas(line,previous:base) else{return nil}
        return line
    }
    func savedAtlas(_ p:AtlasPlan)->AtlasBookmark?{
        book.atlasBookmarks?.first{$0.plan==p && $0.scope==atlasScope}
    }
    func toggleAtlasBookmark(_ turn:AtlasTurn) {
        if let prior=savedAtlas(turn.plan) {book.atlasBookmarks?.removeAll{$0.id==prior.id};return}
        let plan=turn.plan
        let summary=([plan.person,plan.window.title(en),plan.title(en),atlasTerm(plan.term,en),plan.excluded.isEmpty ? "":tr("不含","Except ")+atlasTerm(plan.excluded,en)]).filter{!$0.isEmpty}.joined(separator:" ")
        let name=atlasConversation.turns.count==1 && plan.person.isEmpty ? turn.question:summary
        var list=book.atlasBookmarks ?? []
        list.insert(AtlasBookmark(name:name,plan:plan,scope:atlasScope),at:0);book.atlasBookmarks=list
    }
    func restoreAtlas(_ saved:AtlasBookmark){
        resetAtlasQuestion();atlasScope=saved.scope;atlasFilterOpen=false;showAtlas(saved.plan,saved.name)
    }
    func reviewAtlas(_ row:AtlasRow,accept:Bool) {
        guard let visit=row.match?.visit,item(visit.id)?.visitState == .met,item(row.id) != nil else{return}
        update(row.id){entry in
            if accept {
                entry.ignoredMeetups?.removeAll{$0==visit.id}
                if !entry.atlasLinks.contains(visit.id){entry.tied=(entry.tied ?? [])+[visit.id]}
            } else if entry.ignoredMeetups?.contains(visit.id) != true {
                entry.ignoredMeetups=(entry.ignoredMeetups ?? [])+[visit.id]
            }
        }
    }
}

struct AtlasFeedback:View {
    @EnvironmentObject var s:Store
    var body:some View {
        let c=s.atlasConversation
        VStack(alignment:.leading,spacing:12){
            HStack(spacing:12) {
                IconKey("chevron.left",s.tr("返回","Back"),14){s.undoAtlas()}
                Text(c.pending).font(.system(size:14,weight:.medium)).lineLimit(3)
                Spacer()
                IconKey("xmark",s.tr("新问题","Start over"),14){s.resetAtlasQuestion()}
            }
            if c.loading {ProgressView().controlSize(.small).padding(.leading,8)}
            else{
                Text(c.notice).font(.system(size:13)).foregroundStyle(Color.sub)
                if !c.suggestion.isEmpty{
                    Line5(icon:"arrow.turn.down.right",text:c.suggestion){s.askAtlas(c.suggestion,allowModel:false)}
                }
                ForEach(c.clarify,id:\.self){name in
                    Line5(icon:"person",text:name){s.askAtlas(c.pending,chosen:name,allowModel:false)}
                }
                if c.clarify.isEmpty && c.suggestion.isEmpty {
                    Button{let draft=c.pending;s.undoAtlas();s.atlasSearch=draft}label:{
                        Label(s.tr("改一下","Edit question"),systemImage:"pencil")
                    }.font(.system(size:13,weight:.medium))
                }
            }
        }.padding(.vertical,7)
    }
}

struct AtlasReport:View {
    @EnvironmentObject var s:Store
    let turn:AtlasTurn
    @State private var expanded:String?
    @State private var review=false
    @State private var details=true
    var q:AtlasPlan{turn.plan}
    var caption:String {
        var parts=[q.window.title(s.en),q.person]
        if q.withVisit {parts.append(q.sameDayOnly ? s.tr("见面当天","Same day"):s.tr("见面时","On outings"))}
        if let source=q.onDays {parts.append(source=="activity" ? s.tr("运动当天","Workout days"):s.tr("专注当天","Focus days"))}
        if let t=s.track(q.track){parts.append(t.title(s.en))}
        parts.append(q.place)
        parts.append(atlasTerm(q.term,s.en))
        if !q.excluded.isEmpty{parts.append(s.tr("不含","Except ")+atlasTerm(q.excluded,s.en))}
        parts.append((q.average ? s.tr("平均","Mean "):"")+q.title(s.en))
        return parts.filter{!$0.isEmpty}.joined(separator:"   ")
    }
    var heading:some View {
        HStack(spacing:6){
            IconKey("chevron.left",s.tr("上一步","Back"),15){s.undoAtlas()}
            Text(turn.question).lineLimit(3).font(.system(size:14,weight:.medium))
            Spacer(minLength:2)
            IconKey(s.savedAtlas(q)==nil ? "bookmark":"bookmark.fill",s.tr("保存查询","Save query"),15){s.toggleAtlasBookmark(turn)}
            IconKey("xmark",s.tr("新问题","New question"),14){s.resetAtlasQuestion()}
        }.padding(.horizontal,-9).padding(.top,7)
    }
    var body:some View {
        let result=s.atlasAnswer(q)
        VStack(alignment:.leading,spacing:0) {
            heading
            Text(caption).font(.system(size:12)).foregroundStyle(Color.sub).lineSpacing(4).padding(.vertical,9)
            if q.stockMode != nil && result.unknownUnits {Text(s.tr("部分物品未标价","Some items have no price")).padding(.vertical,12)}else if result.rows.isEmpty {
                Text(q.gapDays == nil ? s.tr("没有符合条件的记录","No matching records"):(q.gapDays ?? 0)>0 ? s.tr("没有达到这个间隔的见面记录","No meetups match this interval"):s.tr("还没有记过和谁见面","No recorded meetups yet")).font(.system(size:14)).padding(.vertical,18)
                if q.visits {Button(s.tr("好友簿","Friends")){s.push(.section(.people))}.font(.callout)}
            }else if result.unknownUnits{
                Text(s.tr("指标或单位不同，分开查看","Different measures or units")).font(.system(size:13)).padding(.vertical,12)
            }else if q.group == nil || q.metric.money && q.metric != .perWear && !q.average {
                Button{details.toggle()}label:{
                    HStack{
                        Text(result.formatted(result.aggregate(result.rows))).font(.system(size:26,weight:.medium)).monospacedDigit()
                        Spacer()
                        if q.group==nil{
                            Text(q.metric == .count ? s.tr("明细","Records"):s.tr("\(result.rows.count) 笔","\(result.rows.count) entries")).font(.system(size:12.5))
                            Glyph(details ? "chevron.up":"chevron.down",11)
                        }
                    }.frame(minHeight:52).contentShape(Rectangle())
                }.disabled(q.group != nil)
            }
            if !result.possible.isEmpty {
                Button{review.toggle()}label:{
                    HStack{
                        Glyph("link",14)
                        Text(s.tr("待核对，未计入","Unconfirmed, excluded"))
                        Spacer()
                        Text(String(Set(result.possible.map(\.id)).count))
                        Glyph(review ? "chevron.up":"chevron.down",11)
                    }.font(.system(size:13)).frame(minHeight:43).contentShape(Rectangle())
                }
                if review {
                    ForEach(Array(result.possible.enumerated()),id:\.offset){_,r in
                        HStack(spacing:5){
                            rowTitle(r)
                            Spacer()
                            Text(result.formatted(r.value)).font(.system(size:12.5))
                            IconKey("xmark",s.tr("排除","Exclude"),13){s.reviewAtlas(r,accept:false)}
                            IconKey("checkmark",s.tr("确认关联","Confirm"),14){s.reviewAtlas(r,accept:true)}
                        }.frame(minHeight:58)
                    }
                }
            }
            if !result.groups.isEmpty && !result.unknownUnits{
                ForEach(result.groups){g in
                    groupLine(g,result)
                    if expanded==g.id {records(g.rows,result)}
                }
            } else if details {records(result.rows,result)}
        }
    }
    func groupLine(_ group:AtlasBucket,_ result:AtlasAnswer)->some View {
        let largest=result.groups.lazy.map(\.value).max() ?? 1
        let ratio=CGFloat(group.value/max(1,largest))
        return HStack(spacing:6) {
            Button{
                if !group.id.isEmpty && (q.group == .person || q.group == .place) {
                    var selected=q
                    if q.group == .person {selected.person=group.label;selected.gapDays=nil}
                    else {selected.place=group.label}
                    selected.group=nil;s.showAtlas(selected,group.label)
                }else {expand(group.id)}
            }label:{
                HStack(spacing:15){
                    Text(group.label).lineLimit(1).frame(minWidth:62,alignment:.leading)
                    if q.gapDays != nil,let last=group.rows.first {
                        Text(shortDate(last.date,s.en)).font(.caption).foregroundStyle(Color.sub)
                        Spacer()
                        Text(Int(group.value)==0 ? s.tr("今天","Today"):String(Int(group.value))+s.tr(" 天前"," days ago")).monospacedDigit()
                    } else {
                    GeometryReader{geo in
                        Capsule().fill(Color.ink.opacity(0.15)).frame(width:max(0,geo.size.width*ratio),height:3)
                    }.frame(height:3)
                    Text(result.formatted(group.value)).font(.system(size:14,weight:.medium)).monospacedDigit()
                    }
                }.frame(minHeight:51).contentShape(Rectangle())
            }
            IconKey(expanded==group.id ? "chevron.up":"chevron.down",s.tr("明细","Details"),11){expand(group.id)}
        }
    }
    func expand(_ id:String){expanded=expanded==id ? nil:id}
    func rowTitle(_ row:AtlasRow)->some View{
        let m=row.item
        let other=row.match?.visit
        let who=other?.attendeeLabel ?? (m.kind == .location ? "":m.attendeeLabel)
        let event=other?.display(s.en) ?? ""
        let showWho=who.folded != q.person.folded || row.match?.evidence == .possible
        var note=[shortDate(row.date,s.en)]
        if showWho && !who.isEmpty {note.append(who)}
        if !row.place.isEmpty && row.place != m.display(s.en){note.append(row.place)}
        if !event.isEmpty && event != m.display(s.en) && !note.contains(event) {note.append(event)}
        return VStack(alignment:.leading,spacing:5){
            Text(m.display(s.en)).font(.system(size:13.5,weight:.medium)).lineLimit(2)
            Text(note.joined(separator:"   ")).foregroundStyle(Color.sub).font(.system(size:11.5)).lineLimit(2)
        }.multilineTextAlignment(.leading)
    }
    func records(_ list:[AtlasRow],_ answer:AtlasAnswer)->some View {
        ForEach(list){row in
            HStack(spacing:5){
                Button{s.push(.screen(.related(row.id)))}label:{
                    HStack(spacing:12){
                        rowTitle(row)
                        Spacer()
                        if q.metric != .count {
                            Text(answer.unknownUnits ? (row.item.measure ?? "")+(row.item.unit ?? ""):answer.formatted(row.value))
                                .monospacedDigit().font(.system(size:13))
                        }
                    }.frame(minHeight:59).contentShape(Rectangle())
                }
                if let link=row.match{
                    Menu{
                        Button(s.tr("查看约见","Open meetup")){s.push(.screen(.related(link.visit.id)))}
                        if link.evidence == .inferred {
                            Button(s.tr("确认关联","Confirm link")){s.reviewAtlas(row,accept:true)}
                            Button(s.tr("排除这次匹配","Exclude match")){s.reviewAtlas(row,accept:false)}
                        }
                    }label:{Glyph(link.evidence == .explicit ? "link":"link.badge.plus",14).frame(width:36,height:40)}
                    .menuStyle(.borderlessButton).fixedSize()
                    .accessibilityLabel(link.evidence == .explicit ? s.tr("已关联","Linked"):s.tr("自动匹配","Matched"))
                }
            }
        }
    }
}

extension AtlasPlan {
    func queryLabel(_ en:Bool)->String {
        if en && person.isEmpty && excluded.isEmpty && gapDays==nil && !withVisit {
            let range=window == .all ? "" : " (\(window.title(true).lowercased()))"
            if visits && group == .person && term.isEmpty && metric == .count {
                return "Meetups by person" + range
            }
            if metric == .measure && average && !term.isEmpty && group==nil {
                return "Average \(term)" + range
            }
        }
        if en && withVisit && !person.isEmpty && metric == .share && !average && !sameDayOnly && term.isEmpty && excluded.isEmpty && group==nil {
            return "My share on outings with \(person)" + (window == .all ? "" : " (\(window.title(true).lowercased()))")
        }
        var parts=[window == .all ? "":window.title(en),person,term,average ? (en ? "Average":"平均"):""]
        if gapDays != nil {
            parts.append(en ? "Days since last meetup":"距上次见面")
            if let n=gapDays,n>0{parts.append(en ? "≥ \(n) days":"至少 \(n) 天")}
        } else {
            if withVisit {parts.append(en ? "On outings":"见面时")}
            parts.append(title(en))
            if let key=group {
                let labels:[AtlasGroup:(String,String)]=[.person:("按人","by person"),.month:("按月","monthly"),.place:("按地点","by place"),.weekday:("按星期","by weekday"),.category:("按类别","by category"),.track:("按主线","by track")]
                if let word=labels[key]{parts.append(en ? word.1:word.0)}
            }
        }
        if !excluded.isEmpty {parts.append((en ? "except ":"不含")+excluded)}
        return parts.filter{!$0.isEmpty}.joined(separator:en ? " ":" ")
    }
}
extension AtlasAnswer {
    func conclusion(_ en:Bool)->String{
        let q=plan
        if rows.isEmpty {
            if !possible.isEmpty{return en ? "The possible matches still need your review.":"有几笔关联还不确定，先没算进去。"}
            if q.gapDays != nil {return en ? "No recorded meetups match that gap.":"还没有符合这个间隔的见面记录。"}
            return en ? "I couldn't find any matching records.":"这次没找到符合条件的记录。"
        }
        if unknownUnits && q.stockMode != nil {return en ? "Some items have no price, so the total is unknown.":"有物品没填价格，暂时算不出总额。"}
        if unknownUnits{return en ? "These measurements use different units.":"记录的单位不同，我把它们分开了。"}
        if let top=groups.first {
            let tied=groups.prefix(while:{$0.value==top.value})
            let who=tied.prefix(4).map(\.label).joined(separator:en ? ", ":"、") + (tied.count>4 ? (en ? " and others":"等"):"")
            if q.gapDays != nil,let day=top.rows.first?.date {
                let n=Int(top.value)
                if n==0{return en ? "You saw \(who) today.":"今天刚见过 \(who)。"}
                return en ? "You last saw \(who) \(n) days ago, on \(shortDate(day,true)).":"最久没见的是 \(who)。上次是 \(shortDate(day,false))，距今 \(n) 天。"
            }
            if q.visits && q.group == .person {
                if en {
                    let count=Int(top.value)
                    let frequency=count==1 ? "once":"\(count) times"
                    return tied.count==1 ? "You met \(who) \(frequency).":"You met \(who) \(frequency) each."
                }
                return "\(who)\(tied.count>1 ? " 各":" ")见了 \(Int(top.value)) 次。"
            }
            return en ? "\(who) comes first at \(formatted(top.value)).":"\(who) 排在第一，\(formatted(top.value))。"
        }
        let value=formatted(aggregate(rows))
        if en && q.withVisit && !q.person.isEmpty && q.metric == .share && !q.average && !q.sameDayOnly {
            return "Your share on outings with \(q.person) came to \(value)."
        }
        if en && q.metric == .measure && q.average && !q.term.isEmpty {
            let suffix=unit.isEmpty ? "" : " " + unit
            let amount=unit.isEmpty ? value : String(value.dropLast(unit.count)) + suffix
            return "Your average \(q.term) was \(amount) across \(rows.count) \(rows.count==1 ? "reading":"readings")."
        }
        if q.metric == .count {return en ? "\(q.queryLabel(true)) has \(rows.count) records.":"\(q.queryLabel(false))，共 \(rows.count) 条。"}
        return en ? "\(q.queryLabel(true)) comes to \(value).":"\(q.queryLabel(false))是 \(value)。"
    }
}
extension Store {
    func cancelLookup(){
        reportJob?.cancel();reportJob=nil;fetchingReport=nil
    }
    func routeLookup(_ text:String,from d:Dialogue)->Bool{
        guard let origin=d.lastMessage,!text.contains("\n"),!text.hasAny(["还能花","还剩多少预算","上次送","再上一次","再上次","什么礼物","今天还有什么安排","明天有什么安排","见过几次","见了几次","提醒我","想买","帮我记","不要查","删除","别查","为什么","原因","预测","怎么回事","多少钱一","应该","怎么办","能不能","要不要"]) else{return false}
        let q=text.speech
        let base=d.topic=="report" ? d.lastReport:nil
        guard base != nil || text.hasAny(["?","？"]) || q.hasAny(["查一下","查查","帮我查","统计","谁","多少","多久","最多","最少","哪个","几次","几天","几件","平均","哪位","查询","几笔","how many","how much","how long","who ","show me","find my"]) else{return false}
        if d.topic=="lookup" || d.topic=="history" || (d.scope == .gift && q.hasAny(["一共","合计","上次"])){return false}
        if [.task,.journal,.gift,.expense,.people].contains(d.scope),q.hasPrefix("那一共"),base==nil{return false}
        if companyQuestion(q) {return false}
        let parsed=readAtlas(text,previous:base)
        switch parsed {
        case .plan(let plan):
            if base != nil && !text.hasAny(["?","？"]) && !q.hasAny(["那","查","呢","多少","最多","只看","只算","以上","按月","换成","上个月","这个月","改成","一共","几次","其中","这个人","那天","排名","跟她","跟他","排除","去掉","how","what","only","last month"]) {return false}
            presentLookup(plan,for:origin);return true
        case .choose(let list) where !list.isEmpty:
            var next=Dialogue(topic:"reportChoice",query:text,lastMessage:origin)
            next.lastReport=base
            update(origin){$0.restricted=true}
            respond("你指的是 "+list.prefix(5).joined(separator:"、")+" 里的哪一位？","Who did you mean, "+list.prefix(5).joined(separator:", ")+"?",next);return true
        default:return false
        }
    }
    func presentLookup(_ plan:AtlasPlan,for origin:UUID){
        guard item(origin) != nil,inUse else{return}
        update(origin){$0.restricted=true}
        var d=Dialogue(topic:"askReport",lookup:plan,lastMessage:origin)
        d.lastReport=thread.lastReport
        let cn=plan.gapDays==0 && plan.person.isEmpty ? "看看你和每位朋友上次见面是什么时候？":"查一下「\(plan.queryLabel(false))」？"
        respond(cn,"Look up \(plan.queryLabel(true))?",d)
    }
    func runLookup(_ id:UUID){
        guard inUse,!storageFailed,fetchingReport==nil,lastLine?.id==id,thread.lastReply==id,let plan=thread.lookup else{return}
        let source=book.entries,stamp=Date(),language=en
        let labels=Dictionary(uniqueKeysWithValues:tracks.map{($0.id,$0.title(language))})
        fetchingReport=id
        reportJob=Task{[weak self] in
            let reply=await Task.detached(priority:.userInitiated){
                AtlasIndex(source,now:stamp).run(plan,scope:AtlasScope(),en:language,tracks:labels)
            }.value
            let elapsed=Date().timeIntervalSince(stamp)
            if elapsed<0.42{try? await Task.sleep(nanoseconds:UInt64(max(0,0.42-elapsed)*1_000_000_000))}
            guard let self,!Task.isCancelled,self.inUse,self.fetchingReport==id else{return}
            defer{self.fetchingReport=nil;self.reportJob=nil}
            guard self.lastLine?.id==id,self.thread.lookup==plan else{return}
            var b=self.book
            guard let i=b.entries.lastIndex(where:{$0.id==id}) else{return}
            b.entries[i].text=reply.conclusion(false)
            b.entries[i].english=reply.conclusion(true)
            b.entries[i].report=plan;b.entries[i].resultCount=reply.rows.count;b.entries[i].restricted=true
            b.dialogue?.lookup=nil;b.dialogue?.topic="report";b.dialogue?.lastReport=plan;b.dialogue?.touched=Date()
            self.book=b
        }
    }
    func showReport(_ m:Item){
        guard let p=m.report else{return}
        table=nil;atlasFilterOpen=false;atlasScope=AtlasScope();atlasKind=""
        resetAtlasQuestion();showAtlas(p,p.queryLabel(en));panel=nil;tab=3;atlasMode=1
    }
}
