import SwiftUI

struct ChoiceBar:View {
    let options:[String]
    @Binding var index:Int
    var equalWidth=false
    var again:(()->Void)?=nil
    @Namespace private var marker
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body:some View {
        HStack(spacing:0) {
            ForEach(options.indices,id:\.self){i in
                Button {
                    if index==i {again?()} else {index=i}
                }label:{
                    Text(options[i]).font(.system(size:13,weight:.medium))
                        .lineLimit(1).minimumScaleFactor(0.85)
                        .foregroundStyle(index==i ? Color.ink:Color.sub)
                        .frame(height:36)
                        .overlay(alignment:.bottom){
                            if index==i {
                                Rectangle().fill(Color.ink).frame(height:1.6)
                                    .matchedGeometryEffect(id:"selection",in:marker)
                                    .transition(.identity)
                            }
                        }
                        .padding(.horizontal,equalWidth ? 0:9)
                        .frame(maxWidth:equalWidth ? .infinity:nil,minHeight:44)
                        .contentShape(Rectangle())
                }.accessibilityAddTraits(index==i ? .isSelected:[])
            }
        }.padding(.horizontal,equalWidth ? 0:-9)
            .animation(reduce ? nil:.easeInOut(duration:0.18),value:index)
    }
}
struct DayPlan:View {
    @EnvironmentObject var s:Store
    var date:Date {s.planDate}
    var rows:[Item] {
        switch s.scope {
        case 1:return s.tasks.filter{!$0.done && $0.day == nil}
        case 2:return s.tasks.sorted{!$0.done && $1.done}
        default:return s.planned(date)
        }
    }
    var records:[Item] {s.book.entries.filter{sameDay($0.date,date) && $0.kind != .task && $0.kind != .chat && $0.kind != .boundary && $0.special != "digest"}}
    var stats:some View {
        let completed=s.tasks.filter{t in t.finished.map{sameDay($0,date)} == true}
        let mins=records.filter{$0.kind == .focus}.compactMap{Int($0.time.prefix(while:{$0.isNumber}))}.reduce(0,+)
        return HStack(spacing:12) {
            Glyph("checkmark.circle",14); Text("\(completed.count)")
            Spacer();Glyph("timer",14);Text("\(mins) min")
            Spacer();Glyph("square.and.pencil",14);Text("\(records.count)")
        }.monospacedDigit().font(.system(size:12.5,weight:.medium)).padding(.horizontal,17).frame(height:38)
            .background(Color.fog,in:RoundedRectangle(cornerRadius:11)).accessibilityElement(children:.combine)
            .accessibilityLabel(s.tr("完成 \(completed.count) 件，专注 \(mins) 分钟，记录 \(records.count) 条","\(completed.count) done, \(mins) minutes, \(records.count) entries"))
    }
    var body:some View {
        VStack(spacing:0){
            HStack(spacing:0){
                ChoiceBar(options:s.en ? ["Day","Later","All"]:["每日","备选","全部"],index:$s.scope)
                Spacer()
                IconKey(s.byCategory ? "number":"flag",s.tr("主线或分类","Tracks or categories"),15){s.byCategory.toggle()}
                IconKey("plus",s.tr("添加","Add"),15){s.push(.plan(nil,nil,s.scope==1 ? nil : s.scope==0 ? date:s.now,nil))}
            }
            if s.scope == 0 {
                HStack {
                    IconKey("chevron.left",s.tr("前一天","Previous day"),13){s.planDate=shiftDay(date,-1)}
                    Spacer()
                    Button {s.planDate=s.now} label:{
                        Text(sameDay(date,s.now) ? s.tr("今天  ","Today  ")+shortDate(date,s.en):date.formatted(.dateTime.year().month().day().weekday().locale(Locale(identifier:s.en ? "en_US":"zh_CN"))))
                            .font(.system(size:13,weight:.semibold)).frame(height:40)
                    }
                    Spacer()
                    IconKey("chevron.right",s.tr("后一天","Next day"),13){s.planDate=shiftDay(date,1)}
                }
                stats
            }
            ScrollView {
                LazyVStack(spacing:0) {
                    if s.scope==0 && sameDay(s.now,date) && !s.scheduledRules(on:date).isEmpty {
                        header("bell",s.tr("规则","Rules")){s.push(.rules)}
                        ForEach(s.scheduledRules(on:date)){r in
                            let log=s.response(r,on:date)
                            HStack {
                                IconKey(log == nil ? "circle":log!.done ? "checkmark.circle.fill":"forward.end",s.tr("确认","Confirm"),16){s.answer(r,0)}
                                Text(r.title(s.en));Spacer()
                                Text(r.due(date).formatted(.dateTime.hour(.twoDigits(amPM:.omitted)).minute().locale(Locale(identifier:"en_GB")))).monospacedDigit().foregroundStyle(Color.sub)
                                if log==nil {IconKey("forward.end",s.tr("今天例外","Skip today"),13){s.answer(r,1)}}
                            }.font(.system(size:13))
                        }
                    }
                    ForEach(s.groups(rows,categories:s.byCategory)) {g in
                        header(g.icon,g.title,detail:"\(g.items.filter(\.done).count)/\(g.items.count)") {
                            s.push(.plan(g.track,s.byCategory ? g.id:nil,s.scope==1 ? nil:s.scope==0 ? date:s.now,nil))
                        }
                        ForEach(g.items){m in
                            TaskRow(item:m,more:true)
                            Divider()
                        }
                    }
                    if rows.isEmpty {EmptyMark()}
                    if s.scope==0 {
                        let extras=s.tasks.filter{t in t.finished.map{sameDay($0,date)}==true && !rows.contains(t)}
                        if !extras.isEmpty {
                            section(s.tr("另外完成","Also finished"))
                            ForEach(extras){m in TaskRow(item:m)}
                        }
                        if !records.isEmpty {
                            section(s.tr("这一天","On this day"))
                            ForEach(records.reversed()){m in EntryRow(item:m);Divider()}
                        }
                    }
                }
            }.frame(maxHeight:.infinity)
            HStack {
                IconKey("flag",s.tr("主线","Tracks"),16){s.push(.tracks)}
                Spacer()
                Text(s.byCategory ? s.tr("按分类","By category"):s.tr("按主线","By track")).font(.system(size:12)).foregroundStyle(Color.sub)
                Spacer()
                IconKey("arrow.uturn.backward.circle",s.tr("重新开始","Fresh start"),17){s.push(.reset)}
            }
        }
    }
    func header(_ icon:String,_ name:String,detail:String="",_ action:@escaping ()->Void)->some View {
        HStack(spacing:9) {
            Glyph(icon,13).frame(width:17)
            Text(name).lineLimit(1).font(.system(size:13,weight:.semibold))
            Spacer()
            Text(detail).font(.system(size:11.5)).foregroundStyle(Color.sub)
            IconKey(icon == "bell" ? "slider.horizontal.3":"plus",s.tr("编辑","Edit"),13,perform:action)
        }.padding(.top,7)
    }
    func section(_ title:String)->some View {
        Text(title).font(.system(size:13,weight:.semibold)).frame(maxWidth:.infinity,alignment:.leading).padding(.top,21).padding(.bottom,4)
    }
}

struct TrackChoice:View {
    @EnvironmentObject var s:Store
    @Binding var id:UUID?
    var inbox=false
    var body:some View {
        Menu {
            Button(inbox ? s.tr("我","Me"):s.tr("收件箱","Inbox")) {id=nil}
            ForEach(s.live){ t in Button {id=t.id} label:{Label(t.title(s.en),systemImage:t.icon)} }
        } label:{
            HStack(spacing:6){
                Glyph(s.track(id)?.icon ?? (inbox ? "person":"tray"),14)
                Text(s.track(id)?.title(s.en) ?? (inbox ? s.tr("我","Me"):s.tr("收件箱","Inbox"))).lineLimit(1)
                Glyph("chevron.down",9)
            }.font(.system(size:12.5,weight:.medium)).frame(minHeight:33)
        }.menuStyle(.borderlessButton).fixedSize(horizontal:false,vertical:true)
    }
}
struct RulePrompt:View {
    @Environment(\.chatColors) private var colors
    @EnvironmentObject var s:Store
    var rule:Boundary
    var body:some View{
        VStack(alignment:.leading,spacing:8) {
            Button{s.push(.rule(rule.id))}label:{
                HStack(spacing:9) {
                    Glyph(rule.icon,15)
                    Text(rule.title(s.en)).font(.system(size:14,weight:.medium)).multilineTextAlignment(.leading)
                }.padding(.horizontal,14).padding(.vertical,11).foregroundStyle(colors.onIncoming).background(colors.incoming,in:RoundedRectangle(cornerRadius:17))
            }
            HStack(spacing:7) {
                action(s.tr("完成","Done"),0)
                if sameDay(s.now,s.now.addingTimeInterval(600)){action(s.tr("晚十分钟","In 10 min"),2)}
                action(s.tr("今天例外","Skip today"),1)
            }
        }.frame(maxWidth:.infinity,alignment:.leading).padding(.vertical,4)
    }
    func action(_ name:String,_ value:Int)->some View{
        Button{s.answer(rule,value,at:Date())}label:{
            Text(name).font(.system(size:12.5,weight:.medium)).padding(.horizontal,12).frame(height:32)
                .background(Color.white,in:Capsule()).overlay(Capsule().strokeBorder(colors.plain ? Color.rule:Color.clear,lineWidth:1))
        }
    }
}
