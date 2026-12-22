import SwiftUI

struct Milestone:Codable,Equatable,Identifiable {
    var id=UUID()
    var stage:Int
    var date:Date
    var note:String
}
extension Store{
    func meetToday(_ name:String)->Item?{
        guard !name.clean.isEmpty,!meetings(name).contains(where:{sameDay($0.date,now)}) else{return nil}
        let planned=withPerson(name).filter{$0.visitState == .date && sameDay($0.planned ?? $0.date,now)}
        var m=visitDraft(planned.count==1 ? planned.first:nil,name:name,stage:.met)
        if m.text.isEmpty {m.text="见面";m.english="Met up"}
        m.date=now;saveRecord(m);return m
    }
    func advanceJob(_ id:UUID,stage:Int,note:String){
        guard var m=item(id),m.kind == .application,(0...4).contains(stage) else{return}
        var steps=m.milestones ?? [Milestone(stage:m.stage ?? 0,date:m.date,note:"")]
        steps.append(Milestone(stage:stage,date:now,note:note.clean))
        m.milestones=steps;m.stage=stage;m.done=stage==4;m.completed=m.done ? now:nil
        saveRecord(m)
    }
    func wear(_ ids:[UUID],on date:Date){
        var b=book
        let pieces=b.entries.filter{ids.contains($0.id) && $0.file?.desk=="closet"}
        guard !pieces.isEmpty else{return}
        let existing=b.entries.firstIndex{$0.kind == .outfit && $0.parts != nil && sameDay($0.date,date)}
        var row=existing.map{b.entries[$0]} ?? Item(kind:.outfit,text:"",date:date,mine:true,file:Detail(desk:"outfit"))
        let old=row.parts ?? []
        row.text=pieces.map(\.text).joined(separator:"   ");row.english=pieces.map{$0.display(true)}.joined(separator:"   ")
        row.parts=pieces.map(\.id);row.tied=row.parts
        for i in b.entries.indices where b.entries[i].file?.desk=="closet" {
            let id=b.entries[i].id
            guard old.contains(id) || pieces.contains(where:{$0.id==id}) else{continue}
            var uses=(b.entries[i].file?.wears ?? []).filter{!sameDay($0,date)}
            if pieces.contains(where:{$0.id==id}){uses.append(date)}
            b.entries[i].file?.wears=uses
        }
        if let existing{b.entries[existing]=row}else{b.entries.append(row)}
        book=b
    }
}
struct FriendHome:View{
    @EnvironmentObject var s:Store
    @State var selected=""
    @State var before:Item?
    @State var after:Item?
    @State var span=45
    var body:some View{
        let names=s.names
        let name=names.contains(selected) ? selected:(names.first ?? "")
        ScrollView{
            VStack(alignment:.leading,spacing:15){
                if !names.isEmpty{
                    ScrollView(.horizontal,showsIndicators:false){
                        HStack(spacing:10){
                            ForEach(names,id:\.self){n in
                                Button{selected=n;s.chosenFriend=n}label:{
                                    VStack(spacing:8){
                                        if let path=s.profile(n)?.file?.photo{
                                            Thumbnail(path:path).frame(width:44,height:44).clipShape(Circle()).overlay(Circle().stroke(n==name ? Color.ink:Color.clear))
                                        }else{
                                            Text(String(n.prefix(1))).font(.system(size:16,weight:.medium))
                                                .frame(width:44,height:44).foregroundStyle(n==name ? Color.white:Color.ink)
                                                .background(n==name ? Color.ink:Color.fog,in:Circle())
                                        }
                                        Text(n).font(.caption).lineLimit(1)
                                    }.frame(width:68)
                                }.accessibilityAddTraits(n==name ? .isSelected:[])
                            }
                        }.padding(.vertical,5)
                    }
                    summary(name)
                }else{
                    MainKey(name:s.tr("添加好友","Add friend")){s.push(.entry("profile",nil,nil))}
                }
                HStack(spacing:0){
                    Button{s.push(.desk("visit"))}label:{ToolFace("person.2",s.tr("约见","Meetups"))}
                    Button{s.push(.list(.birthday))}label:{ToolFace("birthday.cake",s.tr("生日","Birthdays"))}
                    Button{s.push(.list(.gift))}label:{ToolFace("gift",s.tr("礼物","Gifts"))}
                    Button{s.push(.desk("map"))}label:{ToolFace("circle.hexagongrid",s.tr("关系图","Circles"))}
                }.padding(.vertical,10)
            }
        }.onAppear{selected=s.chosenFriend ?? ""}.portalHeader(icon:"person.crop.circle.badge.plus",label:s.tr("好友列表","Directory")){s.push(.desk("profile"))}
    }
    func summary(_ name:String)->some View{
        let all=s.meetings(name)
        let recent=all.filter{$0.date>=dayStart(shiftDay(s.now,1-span))}
        let days=Set(recent.map{dayStart($0.date)})
        let list=s.withPerson(name)
        let topic=list.first{!$0.pendingTopic.isEmpty}
        let birthday=list.first{$0.kind == .birthday}
        let gift=list.first{$0.kind == .gift}
        let met=days.contains(dayStart(s.now))
        return VStack(alignment:.leading,spacing:13){
            HStack{
                Button(s.tr("近 \(span) 天见了 \(recent.count) 次","\(recent.count) meetups in \(span) days")){span=span==45 ? 90:span==90 ? 365:45}
                Spacer()
                if let date=all.first?.date{Text(shortDate(date,s.en)).font(.caption).foregroundStyle(Color.sub)}
            }.padding(.top,17)
            Canvas{ctx,size in
                let count=span==365 ? 31:15
                let gap=size.width/CGFloat(count)
                for i in 0..<span {
                    let hit=days.contains(dayStart(shiftDay(s.now,i+1-span)))
                    let r:CGFloat=span==365 ? 2.4:4
                    let x=gap*(CGFloat(i%count)+0.5),y=(CGFloat(i/count)+0.5)*(span==365 ? 9:17)
                    ctx.fill(Path(ellipseIn:CGRect(x:x-r,y:y-r,width:2*r,height:2*r)),with:.color(hit ? .ink:.fog))
                }
            }.frame(height:span==365 ? 108:CGFloat(span/15*17)).accessibilityHidden(true)
            Button{s.push(.person(name))}label:{
                VStack(alignment:.leading,spacing:7){
                    Text(s.tr("下次见","Next time")).font(.caption).foregroundStyle(Color.sub)
                    Text(topic?.pendingTopic ?? s.tr("留一句话","Leave a note")).multilineTextAlignment(.leading)
                }.frame(maxWidth:.infinity,alignment:.leading)
            }.padding(.vertical,12)
            HStack{
                Button{s.birthdayEntry(name)}label:{Label(birthday.map{shortDate($0.birthday(s.now),s.en)} ?? s.tr("生日","Birthday"),systemImage:"birthday.cake")}
                Spacer()
                Button{s.push(.person(name))}label:{Label(gift?.display(s.en) ?? s.tr("个人档案","Profile"),systemImage:gift==nil ? "person":"gift").lineLimit(1)}
            }.font(.callout).frame(height:40)
            MainKey(name:met ? s.tr("今天见过了  ✓","Met today  ✓"):s.tr("今天见过了","We met today"),ok:!met){
                let prior=list.first{$0.visitState == .date && sameDay($0.planned ?? $0.date,s.now)}
                after=s.meetToday(name);before=prior?.id==after?.id ? prior:nil
            }
            if let after,after.person==name,s.item(after.id)==after{
                HStack{Button(s.tr("补充详情","Add details")){s.editRecord(after)};Spacer()
                    Button(s.tr("撤销","Undo")){if let before{s.saveRecord(before)}else{s.removeRecord(after)};self.after=nil}
                }.font(.caption).padding(.horizontal,4)
            }
        }
    }
}
struct ApplicationsHome:View{
    @EnvironmentObject var s:Store
    @State var choice:UUID?
    @State var note=""
    @State var all=false
    var body:some View{
        let rows=s.book.entries.filter{$0.kind == .application && (all || (($0.stage ?? 0)<4 && s.active($0.track)))}.sorted{($0.milestones?.last?.date ?? $0.date)>($1.milestones?.last?.date ?? $1.date)}
        VStack{
            ScrollView{
                LazyVStack(alignment:.leading,spacing:18){
                    ForEach(rows){m in
                        Button{choice=m.id;note=""}label:{
                            VStack(alignment:.leading,spacing:10){
                                HStack{Text(m.display(s.en)).fontWeight(.medium);Spacer();Text(m.stageName(s.en)).font(.caption)}
                                if let t=s.track(m.track){Text(t.title(s.en)).font(.caption).foregroundStyle(Color.sub)}
                                HStack(spacing:4){ForEach(0..<4,id:\.self){k in Capsule().fill(k<=(m.stage ?? 0) ? Color.ink:Color.fog).frame(height:3)}}
                            }.padding(.vertical,10).opacity((choice ?? rows.first?.id)==m.id ? 1:0.65)
                        }
                    }
                    if rows.isEmpty{EmptyMark()}
                    if let m=rows.first(where:{$0.id==choice}) ?? rows.first {
                        let stage=m.stage ?? 0
                        HStack{
                            Text(s.tr("下一步","Next")).font(.callout)
                            Spacer()
                            IconKey("pencil",s.tr("编辑","Edit"),15){s.editRecord(m)}
                            Menu{
                                ForEach(0..<5,id:\.self){k in
                                    Button(Item(kind:.application,text:"",stage:k).stageName(s.en)){advance(m,k)}
                                }
                            }label:{Glyph("ellipsis",17)}.menuStyle(.borderlessButton).fixedSize()
                        }
                        TextField(s.tr("面试问题、简历版本或备注","Interview, résumé or note"),text:$note,axis:.vertical).lineLimit(1...5).textFieldStyle(.plain)
                        if stage==2 {Button(s.tr("再加一轮面试","Another interview")){advance(m,2)}}
                        MainKey(name:(s.en ? ["Applied","Got an interview","Received offer","Close","Reopen"]:["已投递","收到面试邀请","收到录用通知","结束申请","重新开启"])[min(4,max(0,stage))]){advance(m,stage<4 ? stage+1:0)}
                        ForEach((m.milestones ?? []).reversed()){step in
                            VStack(alignment:.leading,spacing:4){
                                Text(shortDate(step.date,s.en)+"   "+Item(kind:.application,text:"",stage:step.stage).stageName(s.en)).font(.caption).foregroundStyle(Color.sub)
                                if !step.note.isEmpty{Text(step.note)}
                            }
                        }
                    }
                }
            }
            Button(all ? s.tr("进行中","Active"):s.tr("全部申请","All applications")){all.toggle();note=""}.font(.caption).frame(height:36)
        }.portalHeader(icon:"plus",label:s.tr("新增申请","New application")){s.push(.write(.application,nil))}
    }
    func advance(_ m:Item,_ k:Int){s.advanceJob(m.id,stage:k,note:note);choice=m.id;note=""}
}
struct OutfitHome:View {
    @EnvironmentObject var s:Store
    @State var picks=[Int:UUID]()
    @State var pinned=Set<Int>()
    @State var archive=false
    var items:[Item]{s.records(.things).filter{$0.file?.desk=="closet"}}
    func slot(_ m:Item)->Int{
        m.garmentSlot
    }
    func choices(_ i:Int)->[Item]{items.filter{slot($0)==i}}
    func current(_ i:Int)->Item?{let rows=choices(i);return rows.first{$0.id==picks[i]} ?? rows.first}
    func move(_ i:Int,_ delta:Int){
        guard !pinned.contains(i),let m=current(i) else{return}
        let rows=choices(i),n=rows.firstIndex(of:m) ?? 0;picks[i]=rows[(n+rows.count+delta)%rows.count].id
    }
    var body:some View{
        let saved=s.book.entries.last{$0.kind == .outfit && $0.parts != nil && sameDay($0.date,s.now)}
        let ids=(0..<3).compactMap{current($0)?.id}
        VStack{
            ScrollView{
                if archive{FamilyView(id:"closet").frame(minHeight:465)}
                else{
                    if items.isEmpty {EmptyMark()}
                    ForEach(0..<3,id:\.self){i in
                        if let m=current(i){piece(m,i)}
                    }
                    if !ids.isEmpty{
                        let same=Set(saved?.parts ?? [])==Set(ids)
                        MainKey(name:same ? s.tr("已穿这套","Worn today"):saved==nil ? s.tr("今天穿了这套","Wore this today"):s.tr("更换今日搭配","Change outfit"),ok:!same){s.wear(ids,on:s.now)}
                    }
                }
            }
            HStack{
                Button(archive ? s.tr("穿搭","Looks"):s.tr("全部单品","All pieces")){archive.toggle()}
                Spacer()
                Button("Master"){s.panel=nil;s.tab=0;s.composer=s.tr("今天穿什么","What should I wear today?");s.send()}
            }.font(.callout).frame(height:44)
        }.portalHeader(icon:"plus",label:s.tr("新增单品","Add piece")){s.push(.entry("closet",nil,nil))}
        .onAppear{for m in items where saved?.parts?.contains(m.id)==true{picks[slot(m)]=m.id}}
    }
    func piece(_ m:Item,_ i:Int)->some View{
        HStack{
            IconKey("chevron.left",s.tr("上一件","Previous"),14){move(i,-1)}
            Button{s.editRecord(m)}label:{
                VStack(spacing:7){
                    if let photo=m.file?.photo{Thumbnail(path:photo,fit:true).frame(height:104)}
                    else {Glyph(["tshirt","figure.walk","shoe"][i],42,.light).frame(height:92)}
                    Text(m.display(s.en)).lineLimit(1)
                }.frame(maxWidth:.infinity)
            }.simultaneousGesture(DragGesture(minimumDistance:23).onEnded{v in if abs(v.translation.width)>40{move(i,v.translation.width<0 ? 1:-1)}})
            IconKey(pinned.contains(i) ? "lock.fill":"chevron.right",s.tr("下一件","Next"),14){
                if pinned.contains(i){pinned.remove(i)}else{move(i,1)}
            }
        }.padding(.vertical,8).onLongPressGesture{if !pinned.insert(i).inserted{pinned.remove(i)}}
    }
}
