import SwiftUI

struct CircleMap:View{
    @EnvironmentObject var s:Store
    @State var mode=0
    @State var find=""
    var embedded=false
    var search=""
    func ring(_ name:String)->Int {
        if mode==0 {return min(2,max(0,s.profile(name)?.file?.closeness ?? 2))}
        let n=s.meetings(name).filter{$0.date>=shiftDay(s.now,-90)}.count
        return n>2 ? 0:n>0 ? 1:2
    }
    var body:some View{
        let find=embedded ? search:self.find
        let filtered=s.names.filter{find.isEmpty || $0.localizedCaseInsensitiveContains(find) || s.profile($0)?.file?.tag.localizedCaseInsensitiveContains(find)==true}
        let names=filtered.sorted{a,b in ring(a)<ring(b)}
        VStack(spacing:9){
            if !embedded {HStack{SearchLine(find:$find);IconKey("plus",s.tr("新增人物","New person"),16){s.push(.entry("profile",nil,nil))}}}
            HStack{
                ChoiceBar(options:s.en ? ["Closeness","90 days"]:["亲疏","近 90 天见面"],index:$mode)
                Spacer()
                if !embedded {IconKey("link",s.tr("谁认识谁","Connections"),15){s.push(.desk("edge"))}}
            }
            ScrollView{
                if !names.isEmpty{
                    GeometryReader{g in
                        let mid=CGPoint(x:g.size.width/2,y:136)
                        let dots=positions(names,mid)
                        ZStack{
                            ForEach([104,184,260],id:\.self){size in Circle().stroke(Color.rule,lineWidth:0.7).frame(width:CGFloat(size),height:CGFloat(size)).position(mid)}
                            Path{p in
                                for (name,a) in dots {
                                    for peer in s.connections(name) {
                                        if let b=dots.first(where:{$0.key.folded==peer.folded})?.value {
                                            p.move(to:a);p.addLine(to:b)
                                        }
                                    }
                                }
                            }.stroke(Color.sub,style:StrokeStyle(lineWidth:1,dash:[3,3]))
                            Pet().position(mid)
                            ForEach(names,id:\.self){name in
                                if let pt=dots[name]{
                                    Button{s.push(.person(name))}label:{
                                        Text(name.brief(5)).font(.system(size:11.5,weight:.medium)).lineLimit(1).frame(maxWidth:57).padding(.vertical,5).background(Color.white,in:Capsule()).overlay(Capsule().stroke(Color.rule))
                                    }.position(pt)
                                }
                            }
                        }
                    }.frame(height:278)
                }else{EmptyMark()}
                ForEach(names,id:\.self){name in
                    Button{s.push(.person(name))}label:{
                        HStack{
                            Text(name).fontWeight(.medium)
                            if let tag=s.profile(name)?.file?.tag {Text(tag).lineLimit(1).foregroundStyle(Color.sub)}
                            Spacer()
                            let n=s.meetings(name).filter{$0.date>=shiftDay(s.now,-90)}.count
                            Text("\(n)"+s.tr(" 次"," meetups")).foregroundStyle(Color.sub)
                            Glyph("chevron.right",11)
                        }.font(.system(size:13)).frame(height:58)
                    }
                }
            }.frame(maxHeight:.infinity)
        }
    }
    func positions(_ names:[String],_ mid:CGPoint)->[String:CGPoint]{
        var result=[String:CGPoint]()
        for i in 0..<3{
            let group=names.filter{ring($0)==i}.prefix([4,7,11][i])
            let r=CGFloat([52,92,130][i])
            for (n,name) in group.enumerated(){
                let a=CGFloat(n)*2*CGFloat.pi/CGFloat(group.count)-CGFloat.pi/2+CGFloat(i)*0.64
                result[name]=CGPoint(x:mid.x+cos(a)*r,y:mid.y+sin(a)*r)
            }
        }
        return result
    }
}
struct PersonView:View{
    @EnvironmentObject var s:Store
    let name:String
    @State var filter=0
    @State var scope=2
    var body:some View{
        let p=s.profile(name)
        let entries=s.withPerson(name)
        let visits=s.meetings(name)
        let last=visits.first.map{shortDate($0.date,s.en)} ?? "–"
        
        let friends=s.connections(name)
        VStack(spacing:9){
            HStack {
                if let path=p?.file?.photo {Thumbnail(path:path).frame(width:41,height:41).clipShape(Circle())}
                Text(p?.file?.tag ?? "").lineLimit(1)
                Spacer()
                IconKey("pencil",s.tr("人物档案","Profile"),16){s.push(.entry("profile",p?.id,name))}
                Menu{
                    Button(s.tr("约见","Meetup")){s.push(.appointment(nil,name,.idea))}
                    Button(s.tr("送礼","Give a gift")){s.billGift(name,false)}
                    Button(s.tr("收礼","Receive a gift")){s.billGift(name,true)}
                    Button(s.tr("生日","Birthday")){s.birthdayEntry(name)}
                    ForEach(["feeling","edge","contact","introduce"],id:\.self){id in
                        Button(Desk.named(id).title(s.en)){s.push(.entry(id,nil,name))}
                    }
                } label:{Glyph("plus",17)}.menuStyle(.borderlessButton).frame(width:43)
            }
            HStack{
                metric(s.tr("上次见面","Last met"),last)
                metric(s.tr("90 天见面","90 days"),String(visits.filter{$0.date>=shiftDay(s.now,-90)}.count))
                metric(s.tr("见面","Meetings"),String(visits.count))
                let birthday=entries.first{$0.kind == .birthday}
                Button{s.birthdayEntry(name)}label:{
                    metric(s.tr("生日","Birthday"),birthday.map{shortDate($0.birthday(s.now),s.en)} ?? "＋")
                }
            }.padding(.vertical,17)
            if !friends.isEmpty {
                ScrollView(.horizontal,showsIndicators:false){
                    HStack{Glyph("link",14);ForEach(friends,id:\.self){person in
                        Button(person){s.push(.person(person))}.padding(.horizontal,8).frame(height:40)
                    }}
                }
            }
            HStack(spacing:0){
                ToolModes(titles:s.en ? ["History","Meetups","About","Gifts"]:["往来","约见","关于","礼物"],choice:$filter)
                let periods=s.en ? ["30d","1y","All"]:["近一月","近一年","全部"]
                Menu{
                    ForEach(0..<3,id:\.self){i in Button(periods[i]){scope=i}}
                }label:{Text(periods[scope]).font(.system(size:12.5))}.menuStyle(.borderlessButton).fixedSize()
            }
            ScrollView{
                LazyVStack(spacing:0){
                    if filter==3 {
                        HStack{
                            Button(s.tr("送礼","Given")){s.billGift(name,false)}
                            Spacer()
                            Button(s.tr("收礼","Received")){s.billGift(name,true)}
                        }.padding(.vertical,11)
                        }
                    if filter==2,let text=p?.file?.note,!text.isEmpty{Text(text).frame(maxWidth:.infinity,alignment:.leading).padding(.vertical,16)}
                    let rows=entries.filter{m in
                        if scope<2 && m.date<shiftDay(s.now,scope==0 ? -30:-365){return false}
                        if m.id==p?.id || m.file?.desk=="profile" || (filter==0 && m.kind == .birthday){return false}
                        if filter==1{return m.visitState != nil}
                        if filter==2{return m.kind == .birthday || ["feeling","edge"].contains(m.file?.desk ?? "")}
                        if filter==3{return m.kind == .gift}
                        return true
                    }
                    if rows.isEmpty {EmptyMark()}
                    ForEach(rows){m in CabinetRow(m:m)}
                }
            }.frame(maxHeight:.infinity)
            .simultaneousGesture(MagnifyGesture().onEnded{v in
                if v.magnification<0.8{scope=min(2,scope+1)}
                else if v.magnification>1.2{scope=max(0,scope-1)}
            })
        }
    }
    func metric(_ title:String,_ v:String)->some View{
        VStack(spacing:5){Text(v).font(.system(size:14,weight:.medium)).lineLimit(1).minimumScaleFactor(0.7);Text(title).font(.system(size:11)).foregroundStyle(Color.sub)}
        .frame(maxWidth:.infinity)
    }
}
