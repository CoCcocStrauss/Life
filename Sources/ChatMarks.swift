import SwiftUI

private struct InkCheck:Shape {
    func path(in rect:CGRect)->Path{
        var p=Path()
        p.move(to:CGPoint(x:rect.minX+0.5,y:rect.midY))
        p.addLine(to:CGPoint(x:rect.width*0.36,y:rect.maxY-0.7))
        p.addLine(to:CGPoint(x:rect.maxX-0.4,y:rect.minY+0.7))
        return p
    }
}

struct ChatMark:View {
    @EnvironmentObject var s:Store
    @Environment(\.chatColors) private var colors
    @Environment(\.accessibilityReduceMotion) private var reduce
    let origin:UUID
    let mark:ChatReceipt
    let mine:Bool
    @State private var drawn:CGFloat=1
    @State private var revealed=true
    @State private var pulse=false
    @State private var popping=false
    @State private var settling=false
    private func target(_ m:Item,_ index:Int)->some View{
        let name=mark.supplyEvent==nil ? s.filingTitle(m):s.tr("库存","Inventory")
        return Button {
            if mark.supplyEvent != nil {s.openSupply(m.id)}
            else if let live=s.item(m.id){s.editRecord(live)}
        } label:{
            HStack(spacing:4){
                Glyph(mark.supplyEvent==nil ? s.filingIcon(m):"shippingbox",11,.medium)
                Text(name).lineLimit(1)
            }
            .padding(.horizontal,4).frame(minHeight:29).contentShape(Rectangle())
        }
        .accessibilityLabel(s.tr("已收录至","Saved to ")+name)
        .accessibilityHint(s.tr("打开记录","Open record"))
        .contextMenu{
            Button {s.push(.screen(.related(m.id)))} label:{Label(s.tr("来源与关联","Connections"),systemImage:"link")}
            if s.book.dialogue?.undo?.receiptOrigin==origin {
                Button{s.send("undo")} label:{Label(s.tr("撤销这次收录","Undo this save"),systemImage:"arrow.uturn.backward")}
            }
        }
        .opacity(revealed ? 1:0)
        .offset(y:revealed ? 0:-5)
        .animation(reduce || s.book.quiet ? nil:.easeOut(duration:0.19).delay(0.07+Double(min(index,3))*0.055),value:revealed)
    }
    private func destinations(_ entries:[Item])->some View{
        HStack(spacing:5){
            if entries.count>1,entries.allSatisfy({$0.kind == .task}) {
                Glyph("checklist",12)
                Text(s.tr("\(entries.count) 件待办","\(entries.count) tasks"))
            }else {
                ForEach(Array(entries.enumerated()),id:\.element.id){i,m in target(m,i)}
            }
        }
    }
    var body:some View{
        let rows=s.filingItems(mark)
        let event=rows.first?.stockEvents?.first{$0.id==mark.supplyEvent}
        let reversed=mark.supplyEvent != nil && event==nil
        VStack(alignment:mine ? .trailing:.leading,spacing:2) {
        HStack(spacing:5){
            if mark.undone || reversed || rows.isEmpty {
                Glyph("arrow.uturn.backward",10)
                Text(mark.undone || reversed ? s.tr("已撤销","Undone"):s.tr("记录已移除","Record removed"))
            }else if !rows.isEmpty{
                if s.book.dialogue?.undo?.receiptOrigin==origin {
                    Button{s.send("undo")}label:{
                        Glyph("arrow.uturn.backward",11,.medium).frame(width:30,height:29)
                    }.accessibilityLabel(s.tr("撤销这次收录","Undo this save"))
                    .opacity(revealed ? 1:0)
                }
                InkCheck().trim(from:0,to:drawn)
                    .stroke(style:StrokeStyle(lineWidth:1.7,lineCap:.round,lineJoin:.round))
                    .frame(width:11,height:9).foregroundStyle(colors.text).accessibilityHidden(true)
                ViewThatFits(in:.horizontal){
                    destinations(rows).fixedSize()
                    ScrollView(.horizontal,showsIndicators:false){destinations(rows)}
                        .frame(height:29)
                }
            }
        }
        .font(.system(size:11.5,weight:.medium)).foregroundStyle(colors.secondary)
        if !mark.undone,let event,let row=rows.first {
            Button{s.openSupply(row.id)}label:{
                HStack(spacing:8){
                    Glyph(event.lost ? "shippingbox.and.arrow.backward":"minus.circle",14)
                    Text(row.supply?.name ?? row.text).lineLimit(1)
                    Text("−1").monospacedDigit()
                    if event.lost {
                        Text(event.cost.map{s.tr("损失 ¥","Lost ¥")+money($0)} ?? s.tr("价格未知","Unknown cost")).fontWeight(.medium)
                    }
                }.font(.system(size:13)).frame(minHeight:34)
            }.foregroundStyle(colors.text).opacity(revealed ? 1:0)
        }
        else if !mark.undone && !reversed {
            ForEach(rows){row in
                MiniRecord(m:row,mine:mine).opacity(revealed ? 1:0)
                    .scaleEffect(revealed ? 1:0.9,anchor:mine ? .topTrailing:.topLeading)
                    .animation(reduce || s.book.quiet ? nil:.spring(duration:0.27,bounce:0.08),value:revealed)
            }
        }
        }
        .padding(.horizontal,5)
        .frame(maxWidth:.infinity,alignment:mine ? .trailing:.leading)
        .overlay(alignment:mine ? .trailing:.leading) {
            if popping,let entry=rows.first {
                HStack(spacing:7){
                    Glyph(s.filingIcon(entry),15,.medium)
                    Text(s.filingTitle(entry)).font(.system(size:13,weight:.semibold))
                    Text(entry.kind == .task ? s.dayLabel(entry.day ?? entry.date,s.en):entry.attendeeLabel)
                        .lineLimit(1).font(.system(size:12))
                }.padding(.vertical,10).padding(.horizontal,14)
                    .foregroundStyle(colors.onOutgoing).background(colors.outgoing,in:Capsule())
                    .scaleEffect(settling ? 0.48:1,anchor:mine ? .trailing:.leading)
                    .offset(x:settling ? 0:(mine ? -15:15),y:settling ? 0:-16)
                    .opacity(settling ? 0:1)
                    .transition(.scale(scale:0.58,anchor:mine ? .topTrailing:.topLeading).combined(with:.opacity))
                    .allowsHitTesting(false).accessibilityHidden(true)
            }
        }
        .task(id:mark.id){
            guard s.freshReceipt==mark.id,!mark.undone,!rows.isEmpty else{return}
            s.freshReceipt=nil
            guard !reduce,!s.book.quiet else{return}
            drawn=0;revealed=false
            if !mark.undone,rows.count==1,let first=rows.first,first.kind == .task || first.visitState == .met {
                settling=false
                try? await Task.sleep(nanoseconds:35_000_000)
                guard !Task.isCancelled else{drawn=1;revealed=true;return}
                withAnimation(.spring(duration:0.23,bounce:0.13)){popping=true}
                try? await Task.sleep(nanoseconds:180_000_000)
                withAnimation(.easeInOut(duration:0.21)){settling=true}
                try? await Task.sleep(nanoseconds:130_000_000)
            }
            withAnimation(.easeOut(duration:0.19)){drawn=1}
            revealed=true;pulse.toggle()
            try? await Task.sleep(nanoseconds:150_000_000)
            popping=false
        }
        .onDisappear{
            popping=false;drawn=1;revealed=true
        }
        #if os(iOS)
        .sensoryFeedback(.impact(weight:.light,intensity:0.55),trigger:pulse)
        #endif
    }
}

// A review is ephemeral. Only the last turn can accept it.
struct FilingPicker:View {
    @EnvironmentObject var s:Store
    @Environment(\.chatColors) private var colors
    let draft:FilingReview
    var body:some View{
        if draft.rows.count>1 && draft.rows.allSatisfy({$0.kind == .task}){
            VStack(spacing:2){
                ForEach(draft.rows){m in
                    let included = !draft.skipped.contains(m.id)
                    Button {
                        guard var review=s.thread.review,review.origin==draft.origin else{return}
                        if included{review.skipped.append(m.id)}else{review.skipped.removeAll{$0==m.id}}
                        s.book.dialogue?.review=review
                    }label:{
                        HStack(spacing:9){
                            Glyph(included ? "checkmark.circle.fill":"circle",17)
                            VStack(alignment:.leading,spacing:2){
                                Text(m.text).strikethrough(!included).multilineTextAlignment(.leading)
                                if let amount=m.taskBudget {Text(budgetLabel(amount,s.en)).font(.caption)}
                            }
                            Spacer(minLength:5)
                            if let day=m.day,m.unscheduled != true {
                                Text([s.dayLabel(day,s.en),m.time].filter{!$0.isEmpty}.joined(separator:" ")).font(.caption)
                            }
                        }.font(.system(size:13)).frame(minHeight:39).contentShape(Rectangle())
                    }
                }
            }.foregroundStyle(colors.onIncoming)
        }else{
        HStack(spacing:6){
            ScrollView(.horizontal,showsIndicators:false){
                HStack(spacing:6) {
                    ForEach(draft.rows){m in
                        let included = !draft.skipped.contains(m.id)
                        if draft.allowChange==true {
                            Menu {
                                ForEach(["mood","lesson","board","first","dream","journal"],id:\.self){key in
                                    let t=Desk.named(key)
                                    Button{
                                        guard var d=s.thread.review,d.origin==draft.origin else{return}
                                        d.rows=[Item(kind:t.kind,text:m.text,date:m.date,mine:true,file:Detail(desk:key),restricted:true)]
                                        s.book.dialogue?.review=d
                                    }label:{Label(t.title(s.en),systemImage:t.symbol)}
                                }
                            } label:{
                                HStack(spacing:5){
                                    Glyph(s.filingIcon(m),12)
                                    Text(s.filingTitle(m))
                                    Glyph("chevron.down",9)
                                }.padding(.horizontal,10).frame(height:30)
                                    .foregroundStyle(colors.onIncoming).background(colors.incoming,in:Capsule())
                            }.menuStyle(.borderlessButton).fixedSize()
                        } else {
                            Button{
                                guard var d=s.thread.review,d.origin==draft.origin else{return}
                                if included {d.skipped.append(m.id)}else{d.skipped.removeAll{$0==m.id}}
                                s.book.dialogue?.review=d
                            }label:{
                                HStack(spacing:5){
                                    Glyph(s.filingIcon(m),12)
                                    Text(m.kind == .task ? [m.display(s.en).brief(30),s.dayLabel(m.day ?? m.date,s.en),m.time].filter{!$0.isEmpty}.joined(separator:"  "):s.filingTitle(m)).strikethrough(!included)
                                }.padding(.horizontal,10).frame(height:30)
                                    .foregroundStyle(included ? colors.onOutgoing:colors.secondary)
                                    .background(included ? colors.outgoing:Color.clear,in:Capsule())
                            }.disabled(draft.rows.count==1)
                            .accessibilityValue(included ? s.tr("已选","Included"):s.tr("跳过","Skipped"))
                        }
                    }
                }
            }
        }.font(.system(size:12,weight:.medium)).foregroundStyle(colors.onIncoming)
        }
    }
}

struct ReviewAction:View {
    @Environment(\.chatColors) private var colors
    @EnvironmentObject var s:Store
    let draft:InlineSave
    let replyID:UUID
    var body:some View {
        HStack(spacing:8){
            Glyph(draft.symbol,16)
            VStack(alignment:.leading,spacing:3){
                Text(draft.title).font(.system(size:14,weight:.medium)).lineLimit(3)
                Text([draft.isTask ? s.tr("待办","Task"):s.tr("见面","Meetup"),s.dayLabel(draft.date,s.en),draft.time,s.thread.pending?.taskBudget.map{budgetLabel($0,s.en)} ?? ""]
                    .filter{!$0.isEmpty}.joined(separator:"  ")).font(.system(size:11.5))
            }
            Spacer(minLength:0)
            ConfirmPair(submit:submit)
        }.padding(.leading,14).padding(.trailing,5).padding(.vertical,6)
            .foregroundStyle(colors.onIncoming).background(colors.incoming,in:RoundedRectangle(cornerRadius:18))
            .frame(maxWidth:365,alignment:.leading)
    }
    private func submit(_ key:String) {
        guard s.lastLine?.id==replyID,s.thread.lastReply==replyID,s.thread.inlineSave != nil else{return}
        s.send(key)
    }
}

struct ConfirmDot:View {
    @EnvironmentObject var s:Store
    @Environment(\.chatColors) private var colors
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var glow=false
    let action:()->Void
    var body:some View{
        Button{
            #if os(iOS)
            UIImpactFeedbackGenerator(style:.light).impactOccurred()
            #endif
            action()
        }label:{
            Glyph("checkmark",10,.semibold).foregroundStyle(colors.onOutgoing)
                .frame(width:21,height:21).background(colors.outgoing,in:Circle())
                .overlay{Circle().stroke(colors.outgoing,lineWidth:1).scaleEffect(glow ? 1.36:1.08).opacity(glow ? 0.05:0.36)}
                .frame(width:38,height:44).contentShape(Rectangle())
        }.accessibilityLabel(s.tr("确认","Confirm"))
        .onAppear{
            if !reduce && !s.book.quiet {withAnimation(.easeInOut(duration:0.55).repeatCount(4,autoreverses:true)){glow=true}}
        }
    }
}
struct LookupPrompt:View {
    @EnvironmentObject var s:Store
    @Environment(\.chatColors) private var colors
    let m:Item
    var body:some View{
        HStack(spacing:4){
            if s.fetchingReport==m.id {
                ProgressView().controlSize(.small)
                Text(s.tr("查找中…","Looking up…")).font(.system(size:13))
            }else{
                Text(m.display(s.en)).font(.system(size:14)).lineSpacing(2).padding(.horizontal,13).padding(.vertical,10)
                    .foregroundStyle(colors.onIncoming).background(colors.incoming,in:RoundedRectangle(cornerRadius:17))
                ConfirmPair{key in
                    guard s.thread.lastReply==m.id,s.lastLine?.id==m.id else{return}
                    if key=="yes" {s.runLookup(m.id)}else{s.send("no")}
                }
            }
            Spacer(minLength:0)
        }.frame(minHeight:44)
    }
}

extension Store {
    func reviseFromChat(_ m:Item,_ mutate:()->Void){
        guard item(m.id)==m else{return}
        let canUndo=thread.undo?.saved==m && thread.undo?.receiptOrigin != nil
        mutate()
        if canUndo,let current=item(m.id){book.dialogue?.undo?.saved=current}
    }
    func finishInChat(_ m:Item){
        guard m.kind == .task,active(m.track) else{return}
        reviseFromChat(m){toggle(m.id)}
    }
    func moveInChat(_ m:Item,_ date:Date){
        guard m.kind == .task,!m.done,active(m.track) else{return}
        reviseFromChat(m){update(m.id){$0.planned=date;$0.unscheduled=false}}
    }
    func addReliever(_ m:Item){
        guard var b=m.breathing,(b.uses ?? 0)<999 else{return}
        b.uses=(b.uses ?? 0)+1
        if let changed=breathEntry(b,m.date),changed.id==m.id {
            reviseFromChat(m){saveRecord(changed)}
        }
    }
}
struct MiniRecord:View {
    @EnvironmentObject var s:Store
    @Environment(\.chatColors) private var colors
    let m:Item
    let mine:Bool
    var body:some View {
        Group {
            if let id=m.workspace,let w=s.toolByID(id){ProjectTile(tool:w,m:m)}
            else if m.kind == .task {task}
            else if m.visitState == .met {meetup}
            else if m.kind == .expense || m.file?.desk=="stock" {expense}
            else if m.kind == .measure {metric}
            else if let a=m.breathing {
                HStack(spacing:8){
                    Glyph("wind",15)
                    Button{open()}label:{Text(a.summary(s.en)).lineLimit(3)}
                    Button{s.addReliever(m)}label:{Label(s.tr("缓解药 +1","Reliever +1"),systemImage:"plus.circle").labelStyle(.titleOnly).font(.caption).frame(minHeight:40)}
                }
            }
            else if let mood=m.checkInMood {
                Button{open()}label:{
                    HStack{
                        if let n=mood.point {Glyph(n<10 ? "sun.max":n<20 ? "cloud":"moon",14)}
                        Text(mood.summary(s.en)).lineLimit(3)
                    }.frame(minHeight:35)
                }
            }
            else if m.file?.desk=="closet" {garment}
            else if m.file?.desk.isMedia==true {media}
            else if m.kind == .wish {wish}
            else if m.kind == .care {careLine}
            else if m.kind == .application {
                HStack{
                    Button(m.text){open()};Text(m.stageName(s.en)).font(.caption)
                    if (m.stage ?? 0)<3 {IconKey("arrow.right",s.tr("推进","Advance"),13){s.reviseFromChat(m){s.advanceJob(m.id,stage:(m.stage ?? 0)+1,note:"")}}}
                }
            }
            else if m.kind == .clips {
                HStack(spacing:10){
                    Button{open()}label:{Label(m.display(s.en),systemImage:m.file?.desk=="video" ? "play.rectangle":"bookmark").lineLimit(1)}
                    if let u=m.file?.url,let url=URL(string:u),["https","http"].contains(url.scheme ?? "") {
                        Link(destination:url){Glyph("arrow.up.right",13).frame(width:36,height:38)}
                    }
                }.frame(minHeight:36)
            }
            else if m.file?.desk=="trip" {
                HStack(spacing:9){
                    Glyph("suitcase",15)
                    Button{open()}label:{Text(m.display(s.en)).lineLimit(1)}
                    Button(shortDate(m.due ?? m.date,s.en)){s.openDoor(.trip)}
                }.frame(minHeight:38)
            }
            else if m.kind == .places {
                HStack{
                    Button{open()}label:{Label(m.text,systemImage:"mappin.and.ellipse").lineLimit(1)}
                    if m.file?.desk=="go" || m.file?.desk=="went"{
                        Button{s.changePlace(m)}label:{
                            let been=m.file?.desk=="went"
                            Label(been ? s.tr("去过","Visited"):s.tr("想去","To go"),systemImage:been ? "checkmark.circle.fill":"circle")
                        }
                    }
                }.frame(minHeight:38)
            }
            else if m.kind == .journal && m.privateNote != true {
                Button{open()}label:{
                    VStack(alignment:.leading,spacing:7){
                        HStack(spacing:7){
                            Glyph("book.closed",12)
                            Text(shortDate(m.date,s.en)).monospacedDigit()
                            Spacer()
                            Glyph("arrow.up.right",10)
                        }.font(.system(size:11,weight:.medium))
                        Text(m.display(s.en)).font(.system(size:14)).lineSpacing(3)
                            .lineLimit(4).multilineTextAlignment(.leading).fixedSize(horizontal:false,vertical:true)
                    }.foregroundStyle(colors.onIncoming).padding(.horizontal,14).padding(.vertical,12)
                        .frame(maxWidth:265,alignment:.leading)
                        .background(colors.incoming,in:RoundedRectangle(cornerRadius:15,style:.continuous))
                }.accessibilityHint(s.tr("打开日记","Open journal"))
            }
            else if m.kind == .birthday || m.kind == .gift || m.kind == .people || m.kind == .meet {
                HStack(spacing:10) {
                    let name=m.kind == .birthday ? m.text:m.person
                    if !name.isEmpty {Button(name){s.push(.person(name))}.fontWeight(.semibold)}
                    Button{open()}label:{
                        if m.kind == .birthday {Text(shortDate(m.planned ?? m.date,s.en))}
                        else {Text(m.display(s.en)).lineLimit(1)}
                    }
                }.frame(minHeight:40)
            }
            else if m.kind == .outfit {
                Button{s.openDoor(.wardrobe)}label:{Label(m.display(s.en),systemImage:"hanger").lineLimit(2)}.frame(minHeight:38)
            }
            else if m.file?.desk != "letter" && m.privateNote != true{
                Button{open()}label:{Text(m.display(s.en)).lineLimit(1)}.frame(minHeight:36)
            }
        }.font(.system(size:12.5)).foregroundStyle(colors.text).frame(maxWidth:315,alignment:mine ? .trailing:.leading)
    }
    func open(){if let live=s.item(m.id){s.editRecord(live)}}
    var task:some View{
        let date=m.day ?? s.now
        return HStack(spacing:8){
            Button{s.finishInChat(m)}label:{
                Glyph(m.done ? "checkmark.circle.fill":"circle",18).frame(width:36,height:43)
            }.accessibilityLabel(m.done ? s.tr("恢复","Reopen"):s.tr("完成","Complete"))
            Button{open()}label:{
                VStack(alignment:.leading,spacing:2){
                    Text(m.display(s.en)).strikethrough(m.done).lineLimit(2).multilineTextAlignment(.leading)
                    if let amount=m.taskBudget {
                        Text(budgetLabel(amount,s.en)).font(.caption).monospacedDigit().contentTransition(.numericText())
                    }
                }.frame(maxWidth:.infinity,alignment:.leading)
            }
            Menu{
                ForEach(0...2,id:\.self){i in
                    let next=shiftDay(s.now,i)
                    Button(s.dayLabel(next,s.en)){s.moveInChat(m,next)}
                }
                Button(s.tr("其他日期","Other date")){open()}
            }label:{Text(m.done ? s.tr("完成","Done"):m.unscheduled==true ? s.tr("备选","Later"):[s.dayLabel(date,s.en),m.time].filter{!$0.isEmpty}.joined(separator:" ")).font(.caption)}
            .menuStyle(.borderlessButton).fixedSize().disabled(m.done)
        }.padding(.leading,4).padding(.trailing,12).foregroundStyle(colors.onIncoming)
            .background(colors.incoming,in:RoundedRectangle(cornerRadius:15))
    }
    var meetup:some View{
        ScrollView(.horizontal,showsIndicators:false){
            HStack(spacing:8){
                Button(s.dayLabel(m.date,s.en)){open()}.font(.caption)
                ForEach(m.attendees,id:\.self){name in
                    Button{s.push(.person(name))}label:{Text(name).padding(.horizontal,9).frame(height:30).background(colors.control,in:Capsule())}
                }
            }.frame(minHeight:39)
        }.fixedSize(horizontal:false,vertical:true)
    }
    var expense:some View{
        VStack(alignment:mine ? .trailing:.leading,spacing:1){
            HStack(spacing:10){
                if let lot=m.supply{
                    Button{s.openSupply(m.id)}label:{Label(lot.name+"  ×"+String(m.supplyLeft),systemImage:"shippingbox").lineLimit(1).frame(minHeight:38)}
                    if m.supplyLeft>0 {
                        Menu {
                            Button(s.tr("用掉一件","Use one")){s.useInChat(m,lost:false)}
                            Button(s.tr("丢失","Lost")){s.useInChat(m,lost:true)}
                        }label:{Glyph("ellipsis.circle",16)}.menuStyle(.borderlessButton).frame(width:40)
                    }
                }else{Button(m.display(s.en)){open()}.lineLimit(1)}
                if m.kind == .expense {
                    Button{open()}label:{Text("¥"+money(m.cents ?? 0)).font(.system(size:17,weight:.medium)).monospacedDigit()}
                }
            }.frame(minHeight:38)
        }
    }
    @ViewBuilder var careLine:some View{
        let key=m.file?.desk
        if key=="therapy" || m.privateNote==true {
            Button(shortDate(m.date,s.en)){open()}.frame(minHeight:36)
        }else if key=="doctor" {
            HStack(spacing:10){
                Button{open()}label:{Text(shortDate(m.date,s.en)+"   "+m.text).lineLimit(1)}
                IconKey("paperclip",s.tr("关联报告","Link report"),14){s.push(.screen(.link(m.id)))}
                IconKey("calendar.badge.plus",s.tr("复诊待办","Follow-up"),15){s.push(.plan(m.track,nil,m.due,m.id))}
            }
        }else if key=="symptom"{
            HStack(spacing:12){
                Button(m.text){open()}.lineLimit(2)
                let levels=s.en ? ["Mild","Moderate","Strong","Relief"]:["轻","中","重","缓解"]
                if m.done {Text(levels[3])}
                else{
                    Menu{
                        ForEach(levels.indices,id:\.self){i in Button(levels[i]){s.changeCondition(m,stage:i)}}
                    }label:{Text(m.milestones?.last.map{levels[min(3,max(0,$0.stage))]} ?? s.tr("变化","Update"))}
                        .menuStyle(.borderlessButton).fixedSize()
                    IconKey("pills",s.tr("用药","Medication"),15){s.medicineSource=m.id;s.openDoor(.body)}
                }
            }.frame(minHeight:38)
        }else{
            HStack(spacing:8){
                Button{open()}label:{Text(m.display(s.en)).lineLimit(2)}
                if let dose=m.regimen {Text(dose).font(.caption)}
                if key=="activity" || key=="sleep"{
                    Button{s.openDoor(.health)}label:{Glyph("figure.run",15).frame(width:36,height:36)}
                }
            }.frame(minHeight:38)
        }
    }
    var garment:some View{
        let worn=m.file?.wears?.contains{sameDay($0,s.now)}==true
        return HStack(spacing:9){
            if let photo=m.file?.photo{Thumbnail(path:photo,fit:true).frame(width:46,height:52)}
            else{Glyph(["tshirt","figure.walk","shoe"][m.garmentSlot],23)}
            Button(m.display(s.en)){open()}.lineLimit(1)
            Button{s.toggleWear(m.id)}label:{Label(s.tr("今天穿了","Worn today"),systemImage:worn ? "checkmark.circle.fill":"circle").frame(minHeight:40)}
        }
    }
    var metric:some View{
        let key=m.numericMetric(0) ? 0:1
        let unit=m.numericMetric(key)
        let previous=s.book.entries.filter{$0.id != m.id && $0.date<m.date && !$0.hidden && $0.numericMetric(key) && $0.numericUnit(key)==m.numericUnit(key) && $0.readingPhase==m.readingPhase && $0.reading?.afterMinutes==m.reading?.afterMinutes}.max{$0.date<$1.date}
        return Button{open()}label:{
            VStack(alignment:.leading,spacing:3){
            HStack(alignment:.firstTextBaseline){
                Text(m.measure ?? "").font(.system(size:20,weight:.medium))
                Text(unit ? m.numericUnit(key):m.unit ?? "").font(.caption)
                if unit,let old=Double(previous?.measure ?? ""),let value=Double(m.measure ?? ""){
                    Text(String(format:"%+.2f",value-old)).monospacedDigit().font(.caption)
                }
            }.frame(minHeight:32)
            if let detail=m.reading {
                Text(m.readingCaption(s.en,now:s.now)).font(.caption).monospacedDigit()
                if !detail.note.isEmpty {Text(detail.note).lineLimit(2).multilineTextAlignment(.leading)}
            }
            }.padding(.bottom,4)
        }
    }
    var media:some View{
        HStack(spacing:1){
            Button(m.display(s.en)){open()}.lineLimit(1)
            ForEach(1...5,id:\.self){i in
                Button{
                    s.reviseFromChat(m){s.update(m.id){entry in var r=entry.workInfo;r.stars=r.stars==i ? 0:i;entry.review=r}}
                }label:{Glyph(m.workInfo.stars>=i ? "star.fill":"star",14).frame(width:31,height:39)}
                    .accessibilityLabel(s.tr("\(i) 星","\(i) stars"))
            }
        }
    }
    var wish:some View{
        HStack(spacing:7){
            Button{s.reviseFromChat(m){s.saveRecord(m.wishMoved(to:m.done ? 0:1,at:s.now))}}label:{
                Label(m.display(s.en),systemImage:m.done ? "checkmark.circle.fill":"circle").lineLimit(1).frame(minHeight:38)
            }
            Button(m.shelfNumber==0 ? s.tr("放下","Let go"):s.tr("放回","Restore")){
                s.reviseFromChat(m){s.saveRecord(m.wishMoved(to:m.shelfNumber==0 ? 2:0,at:s.now))}
            }.font(.caption)
        }
    }
}

struct ConfirmPair:View {
    @EnvironmentObject var s:Store
    @Environment(\.chatColors) private var colors
    var enabled=true
    let submit:(String)->Void
    var body:some View {
        HStack(spacing:0){
            ConfirmDot{submit("yes")}.disabled(!enabled).opacity(enabled ? 1:0.36)
            Button{submit("no")}label:{
                Glyph("xmark",11,.medium).foregroundStyle(colors.text)
                    .frame(width:34,height:44).contentShape(Rectangle())
            }.accessibilityLabel(s.tr("取消","Cancel"))
        }.fixedSize()
    }
}

// One action surface per assistant message. Editors keep their own controls
// (line selection, category, stock switch) and share only the commitment step.
struct SaveQuestion:View {
    @EnvironmentObject var s:Store
    @Environment(\.chatColors) private var colors
    @Environment(\.accessibilityReduceMotion) private var reduce
    let entry:Item
    let d:Dialogue
    var body:some View {
        HStack(alignment:.center,spacing:3){
            VStack(alignment:.leading,spacing:6){
                Text(entry.display(s.en)).font(.system(size:14.5)).lineSpacing(2)
                    .fixedSize(horizontal:false,vertical:true)
                if let draft=d.review,draft.rows.count>1 || draft.allowChange==true {
                    FilingPicker(draft:draft)
                }
            }.padding(.horizontal,13).padding(.vertical,9)
                .foregroundStyle(colors.onIncoming)
                .background(colors.incoming,in:RoundedRectangle(cornerRadius:17,style:.continuous))
                .background(alignment:.bottomLeading){
                    Tail().fill(colors.incoming).frame(width:16,height:16).scaleEffect(x:-1,y:1).offset(x:-4)
                }
            ConfirmPair(enabled:d.review?.picked.isEmpty != true){key in
                guard s.thread.lastReply==entry.id,s.lastLine?.id==entry.id,s.thread.asksToSave else{return}
                withAnimation(reduce || s.book.quiet ? nil:.easeInOut(duration:0.18)){s.send(key)}
            }
            Spacer(minLength:0)
        }.frame(maxWidth:.infinity,alignment:.leading)
    }
}

struct BudgetQuestion:View {
    @EnvironmentObject var s:Store
    @Environment(\.chatColors) private var colors
    let entry:Item
    let focus:PlanFocus
    var body:some View {
        VStack(alignment:.leading,spacing:4){
            Text(entry.display(s.en)).font(.system(size:14.5))
            ForEach(Array(focus.ids.enumerated()),id:\.element){index,id in
                if let row=s.thread.review?.rows.first(where:{$0.id==id}) ?? s.item(id),!row.hidden{
                    Button{
                        var d=s.thread
                        guard d.lastReply==entry.id,s.lastLine?.id==entry.id,d.planFocus?.ids==focus.ids else{return}
                        _=s.continuePlan(String(index+1),&d,choice:entry.id)
                    }label:{
                        HStack(spacing:8){
                            Glyph("circle",14)
                            Text(row.display(s.en)).lineLimit(2).multilineTextAlignment(.leading)
                        }.font(.system(size:13)).frame(minHeight:35).contentShape(Rectangle())
                    }
                }
            }
        }.padding(.horizontal,13).padding(.vertical,9)
            .foregroundStyle(colors.onIncoming)
            .background(colors.incoming,in:RoundedRectangle(cornerRadius:17,style:.continuous))
            .frame(maxWidth:.infinity,alignment:.leading)
    }
}
