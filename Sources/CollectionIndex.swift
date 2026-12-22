import SwiftUI

// Types and lifecycle states only narrow the same collection.
struct CollectionIndex:View {
    @EnvironmentObject var s:Store
    let room:Kind
    @State var find=""
    @State var selected=0
    @State var type=""
    var options:[String]{
        if room == .wish{return s.en ? ["Open","Maybe","Done","Let go"]:["心愿","考虑中","实现了","放下了"]}
        if room == .places{return s.en ? ["All","Want to go","Visited"]:["全部","想去","去过"]}
        return s.en ? ["All","Video","Images","Files","Posts"]:["全部","视频","图文","资料","动态"]
    }
    var list:[Item]{
        var all=s.records(room)
        if room == .clips && selected==4 {all=s.book.entries.filter{$0.saved && s.visible($0)}.reversed()}
        return all.filter{m in
            guard find.isEmpty || m.searchKey.localizedCaseInsensitiveContains(find) else{return false}
            if room == .wish {
                if !type.isEmpty && type != m.file?.desk{return false}
                switch selected{case 0:return !m.done && m.stage != 2;case 1:return !m.done && m.stage==1;case 2:return m.done;default:return !m.done && m.stage==2}
            }
            if room == .places {return selected==0 || (m.done || m.file?.desk=="went") == (selected==2)}
            switch selected{case 1:return m.file?.desk=="video";case 2:return ["link","board"].contains(m.file?.desk ?? "");case 3:return m.file?.desk=="material";default:return true}
        }
    }
    var body:some View{
        let items=list
        VStack(spacing:7){
            ToolStrip(titles:options,choice:$selected,find:$find){
                if room == .wish{
                    Menu{
                        Button(s.tr("全部","All")){type=""}
                        ForEach(s.tools(room).filter{!$0.virtual}){d in Button(d.title(s.en)){type=d.id}}
                    }label:{Glyph(type.isEmpty ? "line.3.horizontal.decrease.circle":"line.3.horizontal.decrease.circle.fill",16)}.menuStyle(.borderlessButton).frame(width:35)
                }
                Menu {
                    ForEach(s.tools(room).filter{!$0.virtual && $0.id != "saved"}){d in
                        Button(d.title(s.en)){s.openTool(d,create:true)}
                    }
                }label:{Glyph("plus",17)}.menuStyle(.borderlessButton).frame(width:40).accessibilityLabel(s.tr("新增","Add"))
            }
            if room == .clips && selected==0 && find.clean.isEmpty{
                Button{s.push(.section(.places))}label:{
                    HStack(spacing:8){Glyph("map",16);Text(s.tr("地点簿","Places"));Spacer();Text(String(s.records(.places).count)).foregroundStyle(Color.sub)}.font(.callout).frame(height:42).contentShape(Rectangle())
                }
            }
            ScrollView{
                if items.isEmpty {EmptyMark()}
                if room == .clips && selected != 4{
                    LazyVGrid(columns:[GridItem(.flexible(),spacing:16),GridItem(.flexible())],spacing:24){
                        ForEach(items){m in
                            Button{s.push(.viewer(m.id))}label:{
                                VStack(alignment:.leading,spacing:6){Poster(m:m).frame(height:147);Text(m.display(s.en)).font(.system(size:12.5)).lineLimit(1)}
                            }
                        }
                    }
                }else{
                    LazyVStack(spacing:0){
                        ForEach(items){m in CabinetRow(m:m)}
                    }
                }
            }.frame(maxHeight:.infinity)
        }
    }
}
