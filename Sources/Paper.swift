import SwiftUI

struct PaperRow<Content:View>:View{
    @EnvironmentObject var s:Store
    var title:String
    @ViewBuilder var content:()->Content
    init(_ label:String,@ViewBuilder content:@escaping ()->Content){
        title=label;self.content=content
    }
    var body:some View{
        HStack(alignment:.firstTextBaseline,spacing:15){
            Text(title).font(.system(size:12.5)).foregroundStyle(Color.sub)
                .frame(width:s.en ? 99:78,alignment:.leading).fixedSize(horizontal:false,vertical:true)
            content()
        }.frame(maxWidth:.infinity,minHeight:44,alignment:.leading).padding(.vertical,2)
    }
}
struct PaperField:View{
    let name:String
    @FocusState private var editing:Bool
    @Binding var text:String
    var lines:Int
    init(_ name:String,_ v:Binding<String>,_ lines:Int=1){
        self.name=name;_text=v;self.lines=lines
    }
    var body:some View{
        PaperRow(name){
            TextField("",text:$text,prompt:Text("—").foregroundColor(.sub),axis:.vertical)
                .textFieldStyle(.plain).font(.system(size:14)).lineLimit(1...lines)
                .padding(.vertical,9).accessibilityLabel(name).focused($editing)
        }.contentShape(Rectangle()).onTapGesture{editing=true}
    }
}
struct PaperTitle:View{
    let hint:String
    @Binding var text:String
    var body:some View{
        TextField(hint,text:$text,axis:.vertical).textFieldStyle(.plain)
            .font(.system(size:21,weight:.semibold)).lineLimit(1...5)
            .frame(maxWidth:.infinity,minHeight:46,alignment:.leading)
            .padding(.top,6).padding(.bottom,13).accessibilityLabel(hint)
    }
}
struct PaperDate:View{
    @EnvironmentObject var s:Store
    @Binding var date:Date
    var timed=true
    @State private var expanded=false
    var locale:Locale{Locale(identifier:s.en ? "en_US":"zh_CN")}
    var body:some View{
        VStack(alignment:.leading,spacing:4){
            Button{expanded.toggle()}label:{
                HStack(spacing:8){
                    Text(date.formatted(.dateTime.year().month().day().locale(locale))).fixedSize()
                    if timed {Text(date.formatted(.dateTime.hour(.twoDigits(amPM:.omitted)).minute().locale(Locale(identifier:"en_GB"))))}
                    Glyph(expanded ? "chevron.up":"chevron.down",9)
                }.font(.system(size:13.5)).monospacedDigit().frame(minHeight:38)
            }
            if expanded {
                DatePicker(s.tr("日期","Date"),selection:$date,displayedComponents: timed ? [.date,.hourAndMinute]:.date)
                    .datePickerStyle(.compact).labelsHidden().environment(\.locale,locale)
            }
        }
    }
}
struct PaperToggle:ToggleStyle{
    func makeBody(configuration c:Configuration)->some View{
        Button{c.isOn.toggle()}label:{
            HStack(spacing:12){
                c.label.font(.system(size:13.5))
                Spacer(minLength:6)
                Glyph(c.isOn ? "checkmark.circle.fill":"circle",18).foregroundStyle(c.isOn ? Color.ink:Color.sub)
            }.frame(minHeight:44).contentShape(Rectangle())
        }.accessibilityAddTraits(c.isOn ? .isSelected:[])
    }
}
struct PaperCheck:View{
    @EnvironmentObject var s:Store
    let ready:Bool
    let action:()->Void
    var body:some View{
        Button(action:action){
            Glyph("checkmark",18,.semibold).foregroundStyle(ready ? Color.white:Color.sub)
                .frame(width:42,height:42).background(ready ? Color.ink:Color.fog,in:Circle())
        }.disabled(!ready).accessibilityLabel(s.tr("保存","Save"))
    }
}

