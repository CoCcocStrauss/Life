import SwiftUI

struct BodyHome:View {
    @EnvironmentObject var s:Store
    @State var page=0
    @State var name=""
    @State var dose=""
    @State var strength=1
    @State var selected:UUID?
    @State var logDate=Date()
    var body:some View{
        let symptoms=s.records(.care).filter{$0.file?.desk=="symptom" || $0.checkInMood?.physical==true}
        let active=symptoms.filter{!$0.done && $0.file?.desk=="symptom"}
        let current=active.first{$0.id==selected} ?? active.first
        VStack{
            ChoiceBar(options:s.en ? ["Body","Medication","History"]:["感受","用药","历史"],index:$page,equalWidth:true)
            ScrollView{
                VStack(alignment:.leading,spacing:15){
                    if page==0 {
                        if let current {
                            Button{s.editRecord(current)}label:{
                                Text(current.text).font(.title3).fontWeight(.medium);Spacer();Glyph("pencil",14)
                            }
                            Text(shortDate(current.date,s.en)).font(.caption)
                            if active.count>1{
                                Menu(s.tr("其他不适","Other episodes")){ForEach(active){m in Button(m.text){selected=m.id}}}
                            }
                        }
                        TextField(s.tr("哪里不舒服","What hurts?"),text:$name).padField()
                        ChoiceBar(options:s.en ? ["Mild","Moderate","Strong"]:["轻","中","重"],index:$strength,equalWidth:true)
                        PaperDate(date:$logDate)
                        HStack{
                            if let current,name.clean.isEmpty{
                                ChipButton(s.tr("变化","Change")){append(current,stage:strength)}
                                ChipButton(s.tr("用药","Medicine")){selected=current.id;page=1}
                                ChipButton(s.tr("缓解","Relief"),true){append(current,stage:3)}
                            }else{
                                MainKey(name:s.tr("记下不适","Log episode"),ok:!name.clean.isEmpty){
                                    var m=Item(kind:.care,text:name.clean,date:logDate,mine:true,file:Detail(desk:"symptom"))
                                    m.milestones=[Milestone(stage:strength,date:logDate,note:"")]
                                    s.commitTool(m);selected=m.id;name="";logDate=s.now
                                }
                            }
                        }
                        if let current{
                            ForEach((current.milestones ?? []).sorted{$0.date>$1.date}){step in
                                HStack{Text(step.date.formatted(date:.abbreviated,time:.shortened));Spacer()
                                    Text((s.en ? ["Mild","Moderate","Strong","Relief"]:["轻","中","重","缓解"])[step.stage])
                                }.font(.callout)
                            }
                            ForEach(s.book.entries.filter{$0.link==current.id && $0.file?.desk=="medicine"}){m in CabinetRow(m:m)}
                        }
                    }else if page==1{
                        TextField(s.tr("药名","Medication"),text:$name).padField()
                        PaperField(s.tr("用量","Amount"),$dose)
                        PaperDate(date:$logDate)
                        if let m=s.item(selected){Button{selected=nil}label:{Label(m.text,systemImage:"xmark.circle")}.font(.caption)}
                        MainKey(name:s.tr("记录用药","Log medication"),ok:!name.clean.isEmpty){
                            s.commitTool(Item(kind:.care,text:name.clean,date:logDate,mine:true,link:selected,file:Detail(desk:"medicine"),regimen:dose.clean))
                            name="";dose="";logDate=s.now
                        }
                        ForEach(s.records(.care).filter{$0.file?.desk=="medicine" || $0.regimen != nil}){m in
                            CabinetRow(m:m)
                            if let note=m.regimen {Text(note).font(.caption)}
                        }
                    }else{
                        ForEach(symptoms){m in
                            CabinetRow(m:m)
                            if !m.done && m.file?.desk=="symptom"{Button(s.tr("继续跟进","Follow up")){selected=m.id;page=0}.font(.caption)}
                        }
                    }
                }.padding(.top,14)
            }
        } .onAppear{
            page=s.familySelection["symptom"] ?? 0
            if let pending=s.medicineSource {selected=pending;page=1;s.medicineSource=nil}
        }
        .portalHeader(icon:"plus",label:s.tr("新记录","New")){s.push(.entry(page==1 ? "medicine":"symptom",nil,nil))}
    }
    func append(_ m:Item,stage:Int){
        guard logDate>=m.date else{s.error=s.tr("时间早于这次不适的开始","Before the episode started");return}
        var next=m
        next.milestones=(m.milestones ?? [])+[Milestone(stage:stage,date:logDate,note:"")]
        if stage==3{next.done=true;next.completed=logDate}
        s.commitTool(next);logDate=Date()
    }
}

struct VisitHome:View {
    @EnvironmentObject var s:Store
    @State var mode=0
    @State var selected:UUID?
    @State var question=""
    @State var compare=Set<UUID>()
    var body:some View{
        let doctors=s.records(.care).filter{$0.file?.desk=="doctor"}
        let reports=s.records(.care).filter{$0.file?.desk=="report"}
        let chosen=doctors.first{$0.id==selected} ?? doctors.first
        VStack{
            ChoiceBar(options:s.en ? ["Visits","Reports"]:["就医","检查报告"],index:$mode,equalWidth:true)
            ScrollView{
                VStack(alignment:.leading,spacing:12){
                    if mode==0 {
                        if let m=chosen{
                            Button{s.editRecord(m)}label:{
                                Text(m.display(s.en)).font(.title3);Spacer()
                                Text(shortDate(m.due ?? m.date,s.en)).font(.caption)
                            }
                            HStack{
                                TextField(s.tr("想问医生的问题","Ask at this visit"),text:$question).padField()
                                IconKey("plus",s.tr("添加","Add")){s.update(m.id){$0.milestones=($0.milestones ?? [])+[Milestone(stage:0,date:s.now,note:question.clean)]};question=""}.disabled(question.clean.isEmpty)
                            }
                            ForEach(m.milestones ?? []){q in
                                Button{s.update(m.id){row in
                                    if let i=row.milestones?.firstIndex(where:{$0.id==q.id}){row.milestones?[i].stage=1-q.stage}
                                }}label:{Label(q.note,systemImage:q.stage==1 ? "checkmark.circle.fill":"circle")}
                            }
                            if let note=m.file?.note,!note.isEmpty{Text(note).lineSpacing(5)}
                            HStack{
                                Button(s.tr("关联报告","Link report")){s.push(.screen(.link(m.id)))}
                                Spacer()
                                Button(s.tr("复诊待办","Follow-up task")){s.push(.plan(m.track,nil,m.due,m.id))}
                            }.font(.callout).frame(height:42)
                            ForEach(reports.filter{r in r.link==m.id || m.tied?.contains(r.id)==true || r.tied?.contains(m.id)==true}){r in CabinetRow(m:r)}
                            ForEach(doctors){visit in
                                Button{selected=visit.id;question=""}label:{HStack{Text(visit.text);Spacer();Text(shortDate(visit.date,s.en))}.frame(minHeight:44)}
                            }
                        }else{MainKey(name:s.tr("添加就诊","Add visit")){s.push(.entry("doctor",nil,nil))}}
                    }else{
                        if compare.count==2{
                            HStack(alignment:.top,spacing:12){
                                ForEach(reports.filter{compare.contains($0.id)}){r in
                                    Button{s.editRecord(r)}label:{
                                        VStack(alignment:.leading,spacing:8){
                                            if let path=r.file?.photo {Thumbnail(path:path,fit:true).frame(height:180)}
                                            Text(shortDate(r.date,s.en)).font(.caption);Text(r.text);Text(r.file?.note ?? "").font(.callout)
                                        }.frame(maxWidth:.infinity,alignment:.leading)
                                    }
                                }
                            }
                        }
                        ForEach(reports){m in
                            HStack{
                                CabinetRow(m:m)
                                IconKey(compare.contains(m.id) ? "checkmark.circle.fill":"circle",s.tr("比较","Compare"),17){
                                    if compare.contains(m.id){compare.remove(m.id)}else if compare.count<2{compare.insert(m.id)}
                                }
                            }
                        }
                        if reports.isEmpty{MainKey(name:s.tr("添加报告","Add report")){s.push(.entry("report",nil,nil))}}
                    }
                }.padding(.top,12)
            }
        }.onAppear{mode=s.familySelection["doctor"] ?? 0}
        .portalHeader(icon:"plus",label:s.tr("新增","Add")){s.push(.entry(mode==1 ? "report":"doctor",nil,nil))}
    }
}
struct SupplyEvent:Codable,Equatable,Identifiable {
    var id=UUID()
    var date:Date
    var lost:Bool
    var cost:Int?
}
struct SupplyLot:Equatable {
    var name:String
    var count:Int
    var unit:String
    static func parse(_ title:String,force:Bool=false)->SupplyLot? {
        let raw=title.dropPattern(#"^(?:我|今天|刚|刚刚|又|新)*(?:购买了?|买了?|补货|购入|囤了|bought |paid for )?\s*"#)
        guard !raw.isEmpty,raw.count<55,!raw.hasAny(["，","、","和","以及","退款","退货","运费"," gift","送给","?","？"]) else{return nil}
        let prefix=raw.match(#"^([一二三四五六七八九十两\d]{1,4})\s*(盒|包|瓶|支|套|卷|袋|片|罐|个|条|件|packs? of )\s*(.+)$"#)
        let suffix=raw.match(#"^(.+?)\s*[x×*]?\s*([一二三四五六七八九十两\d]{1,4})\s*(盒|包|瓶|支|套|卷|袋|片|罐|个|条|件)$"#)
        let name=(prefix?[3] ?? suffix?[1] ?? raw).clean
        let words=["卫生巾","卫生棉","护垫","棉条","纸巾","抽纸","湿巾","卷纸","厕纸","卫生纸","洗发水","护发素","沐浴露","洗衣液","洗衣粉","洗洁精","牙膏","牙刷","面膜","棉签","卸妆棉","化妆棉","防晒霜","洗面奶","隐形眼镜","垃圾袋","保鲜膜","电池","香皂","洗手液","消毒液","sanitary pads","menstrual pads","tampons","toilet paper","tissues","shampoo","toothpaste","detergent","batteries","soap"]
        guard force || words.contains(where:{name.folded.hasSuffix($0)}) || prefix != nil && !["个","件","条","套"].contains(prefix?[2] ?? "") else{return nil}
        guard let n=Moment.number(prefix?[1] ?? suffix?[2] ?? "1"),n>0,n<=9999 else{return nil}
        return SupplyLot(name:name,count:n,unit:prefix?[2] ?? suffix?[3] ?? "")
    }
}
extension Item {
    var supply:SupplyLot? {
        if kind == .things && file?.desk=="stock" {return SupplyLot(name:text,count:max(0,stockCount ?? 0),unit:"")}
        guard kind == .expense,inventoryEnabled != false,workspace==nil,paid==nil,(cents ?? 0)>0 || stockEvents?.isEmpty==false else{return nil}
        return SupplyLot.parse(text,force:inventoryEnabled==true || stockEvents?.isEmpty==false)
    }
    var supplyLeft:Int{
        if kind == .expense && cents==0 {return 0}
        return max(0,(supply?.count ?? 0)-(stockEvents?.count ?? 0))
    }
    var remainingValue:Int?{
        guard let cost=cents,supply != nil else{return nil}
        if kind == .things {return cost*supplyLeft}
        return (stockEvents ?? []).reduce(cost){max(0,$0-($1.cost ?? 0))}
    }
    var lossValue:Int{(stockEvents ?? []).filter(\.lost).compactMap(\.cost).reduce(0,+)}
    var nextCost:Int?{
        guard supplyLeft>0,let cost=remainingValue else{return nil}
        return (cost+supplyLeft/2)/supplyLeft
    }
}
extension Store {
    var inventory:[Item]{
        book.entries.filter{!$0.hidden && $0.workspace==nil && $0.date<=max(now,Date()) && $0.supply != nil}.sorted{$0.date>$1.date}
    }
    func openSupply(_ id:UUID){selectedStock=id;push(.screen(.family("stock")))}
    @discardableResult func useSupply(_ id:UUID,lost:Bool)->Bool{
        guard var row=item(id),row.supplyLeft>0 else{return false}
        let event=SupplyEvent(date:now,lost:lost,cost:row.nextCost)
        row.stockEvents=(row.stockEvents ?? [])+[event];saveRecord(row)
        guard !storageFailed else{return false}
        if lost {showToast(event.cost.map{tr("损失 ¥","Lost ¥")+money($0)} ?? tr("已标丢失，价格未知","Lost, price unknown"))}
        return true
    }
    func undoSupply(_ id:UUID){
        guard var row=item(id),row.stockEvents?.isEmpty==false else{return}
        row.stockEvents?.removeLast();saveRecord(row)
    }
}
struct InventoryHome:View {
    @EnvironmentObject var s:Store
    @State var mode=0
    @State var selected:UUID?
    @State var adding=false
    @State var name=""
    @State var number="1"
    @State var price=""
    var items:[Item] {
        s.inventory.filter{m in mode==0 || (mode==1 && m.supplyLeft<=(m.threshold ?? 0)) || (mode==2 && m.stockEvents?.contains(where:{$0.lost})==true)}
    }
    var body:some View {
        VStack{
            ChoiceBar(options:s.en ? ["Inventory","Restock","Lost"]:["库存","补货","丢失"],index:$mode,equalWidth:true)
            ScrollViewReader{reader in
                ScrollView{
                    LazyVStack(alignment:.leading,spacing:10){
                        if adding {editor}
                        if items.isEmpty && !adding {EmptyMark()}
                        ForEach(items){m in
                            if let lot=m.supply {supplyLine(m,lot).id(m.id)}
                        }
                    }
                }.onAppear{
                    if let id=s.selectedStock {selected=id;s.selectedStock=nil;DispatchQueue.main.async{reader.scrollTo(id,anchor:.top)}}
                }
            }
        }.portalHeader(icon:adding ? "xmark":"plus",label:s.tr("添加","Add")){adding.toggle()}
    }
    var editor:some View{
        VStack{
            PaperTitle(hint:s.tr("物品名称","Name"),text:$name)
            PaperField(s.tr("数量","Quantity"),$number)
            PaperField(s.tr("单价","Unit price"),$price)
            let count=Int(number) ?? 0
            MainKey(name:s.tr("加入库存","Add"),ok:!name.clean.isEmpty && (1...9999).contains(count) && (price.isEmpty || validPrice(price) != nil)){
                let m=Item(kind:.things,text:name.clean,date:s.now,mine:true,cents:validPrice(price),file:Detail(desk:"stock"),stockCount:count)
                s.commitTool(m);name="";number="1";price="";adding=false;mode=0
            }
        }
    }
    func supplyLine(_ m:Item,_ lot:SupplyLot)->some View {
        let losses=(m.stockEvents ?? []).filter(\.lost)
        let cost=m.nextCost.map{"¥"+money($0)} ?? "—"
        return VStack(alignment:.leading,spacing:9){
            Button{selected=selected==m.id ? nil:m.id} label:{
                HStack{
                    VStack(alignment:.leading,spacing:6){
                        Text(lot.name).font(.system(size:15,weight:.medium))
                        Text(shortDate(m.date,s.en)+"    "+cost).font(.caption).foregroundStyle(Color.sub)
                    }
                    Spacer()
                    if mode==2 {Text(losses.contains{$0.cost==nil} ? s.tr("价格未知","No price"):"−¥"+money(m.lossValue))}
                    else{Text(String(m.supplyLeft)+(s.en ? "":lot.unit)).monospacedDigit()}
                }.frame(minHeight:60).contentShape(Rectangle())
            }
            if selected==m.id {
                HStack{
                    ChipButton(s.tr("用掉一件","Use one")){s.useSupply(m.id,lost:false)}
                    ChipButton(s.tr("丢失","Lost")){s.useSupply(m.id,lost:true)}
                }.disabled(m.supplyLeft==0).opacity(m.supplyLeft==0 ? 0.45:1)
                stockActions(m,lot)
                ForEach(losses.reversed()){e in
                    HStack{Text(shortDate(e.date,s.en));Spacer();Text(e.cost.map{s.tr("损失 ¥","Lost ¥")+money($0)} ?? s.tr("价格未知","No price"))}
                }
            }
        }.font(.system(size:13.5))
    }
    @ViewBuilder func stockActions(_ m:Item,_ lot:SupplyLot)->some View {
        if m.kind == .expense {
            Button{s.editRecord(m)}label:{Label(s.tr("原账单   ¥","Payment   ¥")+money(m.cents ?? 0),systemImage:"creditcard")}.frame(minHeight:40)
        }else{
            Stepper(s.tr("现有 ","In stock ")+String(m.supplyLeft),value:Binding(get:{m.supplyLeft},set:{n in s.update(m.id){$0.stockCount=n+($0.stockEvents?.count ?? 0)}}),in:0...99999)
        }
        Stepper(s.tr("补货线  ","Reorder at  ")+String(m.threshold ?? 0),value:Binding(get:{m.threshold ?? 0},set:{n in s.update(m.id){$0.threshold=n}}),in:0...99999)
        HStack{
            Button(s.tr("补货","Restock")){s.ledgerInput=CashDraft(category:2,title:lot.name,addToStock:true);s.push(.section(.finance))}
            Spacer()
            if m.stockEvents?.isEmpty==false {
                Button(s.tr("撤销上次变动","Undo last change")){s.undoSupply(m.id)}
            }
        }.frame(minHeight:42)
    }
}
struct ItemHome:View{
    @EnvironmentObject var s:Store
    @State var place=""
    @State var mode=0
    @State var query=""
    let keys=["location","borrow","warranty","shelf"]
    var body:some View{
        let rows=s.records(.things).filter{Desk.named(keys[mode]).matches($0) && (query.clean.isEmpty || $0.searchKey.localizedCaseInsensitiveContains(query.clean))}
        let spaces=Set(rows.map{$0.person}.filter{!$0.isEmpty}).sorted()
        VStack{
            ChoiceBar(options:s.en ? ["Items","Loans","Warranty","Beauty"]:["物品","借还","保修","美妆"],index:$mode,equalWidth:true)
            SearchLine(find:$query)
            if mode==0 && !spaces.isEmpty{
                ScrollView(.horizontal,showsIndicators:false){
                    HStack{ForEach([""]+spaces,id:\.self){p in
                        Button(p.isEmpty ? s.tr("全部","All"):p){place=p}.foregroundStyle(p==place ? Color.ink:Color.sub).padding(.trailing,10).frame(height:42)
                    }}
                }
            }
            ScrollView{
                LazyVStack(spacing:0){
                    if rows.isEmpty{EmptyMark()}
                    ForEach(rows.filter{mode != 0 || !spaces.contains(place) || $0.person==place}){m in
                        HStack{
                            CabinetRow(m:m)
                            if mode==0{Text(m.person).lineLimit(1).font(.callout)}
                            if mode==1 {IconKey(m.done ? "checkmark.circle.fill":"circle",s.tr("归还","Return"),16){s.toggle(m.id)}}
                        }
                    }
                }
            }
        }.portalHeader(icon:"plus",label:s.tr("新增","Add")){s.openTool(.named(keys[mode]),create:true)}
          .onAppear{mode=[0,2,3][min(2,s.familySelection["location"] ?? 0)]}
    }
}
