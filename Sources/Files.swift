import SwiftUI
import PhotosUI
import AVKit
import QuickLook
import LinkPresentation
import UniformTypeIdentifiers

struct LocalFiles {
    let folder:URL
    func url(_ name:String?)->URL? {
        guard let name,!name.isEmpty,name==(name as NSString).lastPathComponent,name != "..",name != "." else{return nil}
        return folder.appendingPathComponent(name)
    }
    func prepare()throws{
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
    }
    func add(_ data:Data,ext:String="jpg")throws ->String {
        try prepare()
        let key=UUID().uuidString+"."+ext
        try data.write(to:url(key)!,options:[.atomic,.completeFileProtection])
        return key
    }
    func copy(_ source:URL)throws ->String{
        let access=source.startAccessingSecurityScopedResource()
        defer {if access {source.stopAccessingSecurityScopedResource()}}
        try prepare()
        let key=UUID().uuidString+"."+source.pathExtension
        let path=url(key)!
        try FileManager.default.copyItem(at:source,to:path)
        #if os(iOS)
        try FileManager.default.setAttributes([.protectionKey:FileProtectionType.complete],ofItemAtPath:path.path)
        #endif
        return key
    }
    static func jpeg(_ data:Data)->Data? {
        guard let src=CGImageSourceCreateWithData(data as CFData,nil) else{return nil}
        let opts:[CFString:Any]=[kCGImageSourceCreateThumbnailFromImageAlways:true,kCGImageSourceThumbnailMaxPixelSize:1100,kCGImageSourceCreateThumbnailWithTransform:true]
        guard let image=CGImageSourceCreateThumbnailAtIndex(src,0,opts as CFDictionary) else{return nil}
        let out=NSMutableData()
        guard let dest=CGImageDestinationCreateWithData(out,UTType.jpeg.identifier as CFString,1,nil) else{return nil}
        CGImageDestinationAddImage(dest,image,[kCGImageDestinationLossyCompressionQuality:0.84] as CFDictionary)
        guard CGImageDestinationFinalize(dest) else{return nil}
        return out as Data
    }
}
extension Store {
    var files:LocalFiles {
        let base=url?.deletingLastPathComponent() ?? FileManager.default.temporaryDirectory
        return LocalFiles(folder:base.appendingPathComponent("LifeMedia",isDirectory:true))
    }
}
struct Thumbnail:View {
    @EnvironmentObject var s:Store
    let path:String
    var fit=false
    @State var image:CGImage?
    var body:some View{
        GeometryReader{g in
            if let image {Image(decorative:image,scale:1).resizable().aspectRatio(contentMode:fit ? .fit:.fill).frame(width:g.size.width,height:g.size.height).clipped()}
            else {Color.fog}
        }.task(id:path){
            guard let url=s.files.url(path) else{return}
            let result=await Task.detached(priority:.utility){ () -> CGImage? in
                guard let src=CGImageSourceCreateWithURL(url as CFURL,nil) else{return nil}
                return CGImageSourceCreateImageAtIndex(src,0,nil)
            }.value
            if !Task.isCancelled {image=result}
        }
    }
}
struct Poster:View{
    @EnvironmentObject var s:Store
    var m:Item
    var fit=false
    var body:some View{
        ZStack {
            if let photo=m.file?.photo {Thumbnail(path:photo,fit:fit)}
            else {
                Color.fog
                VStack(spacing:11){
                    Glyph(m.desk?.symbol ?? m.kind.icon,23)
                    if let link=WebClip.parse(m.file?.url ?? "") {
                        Text(link.xhs ? s.tr("小红书","RedNote"):link.url.host ?? "").font(.system(size:11.5,weight:.medium))
                    }
                }
            }
        }.overlay(alignment:.bottomTrailing){
            if let file=m.file,file.attachment != nil || !file.url.isEmpty {
                Glyph(file.attachment==nil ? "arrow.up.right":file.desk=="video" ? "play.fill":"doc",12)
                    .foregroundStyle(.white).frame(width:26,height:26).background(Color.ink,in:Circle()).padding(9)
            }
        }.clipShape(RoundedRectangle(cornerRadius:12))
    }
}
struct SavedView:View {
    @EnvironmentObject var s:Store
    @Environment(\.openURL) var openURL
    let record:Item
    @State var player:AVPlayer?
    @State var preview:URL?
    var body:some View{
        let f=record.file ?? Detail(desk:"link")
        let site=WebClip.parse(f.url)
        let local=s.files.url(f.attachment)
        ScrollView{
            VStack(alignment:.leading,spacing:13){
                if let player {VideoPlayer(player:player).frame(height:253).clipShape(RoundedRectangle(cornerRadius:12))}
                else {
                    Button{
                        if let local {preview=local}
                        else if let site {openURL(site.url)}
                        else {preview=s.files.url(f.photo)}
                    }label:{Poster(m:record,fit:true).frame(height:f.photo==nil ? 148:283)}
                }
                HStack {
                    Text(record.display(s.en)).font(.system(size:16,weight:.semibold)).fixedSize(horizontal:false,vertical:true)
                    Spacer()
                    IconKey("pencil",s.tr("编辑","Edit"),16){s.editRecord(record)}
                }
                HStack{
                    if let site {Link((site.xhs ? s.tr("小红书","RedNote"):site.url.host ?? "")+" ↗",destination:site.url)}
                    Spacer();Text(shortDate(record.date,s.en))
                }.foregroundStyle(Color.sub).font(.system(size:12))
                if !f.note.isEmpty{Text(f.note).padding(.vertical,12).lineSpacing(5).fixedSize(horizontal:false,vertical:true)}
                if !f.marker.isEmpty{
                    Button{
                        if let parts=f.marker.match(#"^(\d+):([0-5]\d)"#),let min=Double(parts[1]),let sec=Double(parts[2]){
                            player?.seek(to:CMTime(seconds:min*60+sec,preferredTimescale:600))
                        }
                    }label:{Label(f.marker,systemImage:"clock").font(.system(size:12.5)).monospacedDigit().frame(minHeight:38)}
                }
                HStack(spacing:10){
                    if !record.person.isEmpty {Button{s.push(.person(record.person))}label:{Label(record.person,systemImage:"person")}}
                    if !f.place.isEmpty {Label(f.place,systemImage:"mappin")}
                    Spacer();Text(f.tag).lineLimit(1)
                }.font(.system(size:12.5))
            }
        }.frame(maxHeight:.infinity).quickLookPreview($preview)
        .onAppear{if f.desk=="video",let local{player=AVPlayer(url:local)}}
        .onDisappear{player?.pause()}
    }
}

struct RecordEditor:View{
    @EnvironmentObject var s:Store
    @State var record:Item
    @State var f:Detail
    @State var price:String
    @State var image:PhotosPickerItem?
    @State var importing=false
    @State var fetching=false
    @State var preview:URL?
    @State var chosen:Data?
    @State var attachment:URL?
    @State var showDelete=false
    @State var sendCloset=false
    @State var sendLedger=false
    @State var editorText:String
    @State var paidText=""
    @State var regimen=""
    @State var shared=false
    @State var due=false
    @State var next=Date()
    @State var cycle=1
    @State var showLinks=false
    let isNew:Bool
    var tool:Desk {Desk.named(f.desk)}
    init(tool:Desk,original:Item?,prefill:String?,en:Bool){
        var r=original ?? Item(kind:tool.kind,text:"",mine:true)
        var info=r.file ?? Detail(desk:tool.id)
        if let prefill,!prefill.isEmpty {
            if tool.room == .clips,let link=WebClip.parse(prefill){info.url=link.url.absoluteString;r.text=link.title}
            else if tool.room == .people && !tool.isPerson {r.person=prefill}
            else {r.text=prefill}
        }
        isNew=original==nil
        _record=State(initialValue:r);_editorText=State(initialValue:r.display(en))
        _f=State(initialValue:info);_price=State(initialValue:r.cents.map(money) ?? "")
    }
    func field(_ cn:String,_ en:String,_ binding:Binding<String>,_ n:Int=1)->some View{
        PaperField(s.tr(cn,en),binding,n)
    }
    var cents:Int? {
        guard price.clean.match(#"^\d{1,10}([.,]\d{1,2})?$"#) != nil,let v=Double(price.clean.replacingOccurrences(of:",",with:".")) else{return nil}
        return Int((v*100).rounded())
    }
    var ready:Bool{
        if shared && (validPrice(paidText) ?? -1)<(cents ?? 0){return false}
        if shared && record.person.clean.isEmpty{return false}
        if tool.isPerson && editorText.clean.isEmpty{return false}
        if fetching || (!price.isEmpty && cents==nil) || tool.room == .finance && cents==nil {return false}
        if tool.room == .clips && !f.url.isEmpty && WebClip.parse(f.url)==nil {return false}
        if tool.room == .people && !tool.isPerson && record.person.clean.isEmpty {return false}
        if tool.peer && (f.peer.clean.isEmpty || f.peer.folded==record.person.clean.folded) {return false}
        return !editorText.clean.isEmpty || chosen != nil || attachment != nil || !f.url.isEmpty || tool.peer || f.desk=="visit" || f.desk=="contact"
    }
    var body:some View{
        VStack(spacing:4) {
            ScrollView{
                VStack(alignment:.leading,spacing:4){
                    if tool.room == .clips {clipMode}
                    PaperTitle(hint:tool.isPerson ? s.tr("姓名","Name"):s.tr("内容","Title"),text:$editorText)
                    if let chosen {
                        #if os(macOS)
                        if let x=NSImage(data:chosen){Image(nsImage:x).resizable().scaledToFit().frame(maxHeight:200)}
                        #else
                        if let x=UIImage(data:chosen){Image(uiImage:x).resizable().scaledToFit().frame(maxHeight:200)}
                        #endif
                    } else if let photo=f.photo {
                        Button{preview=s.files.url(photo)}label:{Thumbnail(path:photo).frame(height:168).clipShape(RoundedRectangle(cornerRadius:12))}
                    }
                    if tool.room == .clips {clipFields}
                    if tool.room == .people && !tool.isPerson {field("姓名","Name",$record.person)}
                    if tool.peer {field("另一位","Other person",$f.peer)}
                    extras
                    specialized
                    field("随手记","Note",$f.note,9)
                    if let path=f.attachment {Button(s.tr("查看附件","View file")){preview=s.files.url(path)}}
                    if let attachment {Text(attachment.lastPathComponent).font(.caption)}
                    PaperRow(s.tr("时间","When")){PaperDate(date:$record.date)}
                    HStack(spacing:8) {
                        if !isNew {IconKey("link",s.tr("来源与关联","Connections"),16){s.push(.screen(.related(record.id)))}}
                        Spacer()
                        if !record.confidential && tool.room != .care && tool.room != .finance && tool.room != .people && f.desk != "letter" || record.restricted==true {
                            IconKey(record.restricted==true ? "eye.slash":"eye",s.tr("动态可见性","Feed visibility"),16){record.restricted=record.restricted != true}
                        }
                        if f.desk=="report" || tool.room == .clips {
                            IconKey("paperclip",s.tr("附件","Attach"),17){importing=true}
                        }
                        if tool.photos {
                            PhotosPicker(selection:$image,matching:.images){Glyph("photo",17).frame(width:35,height:38)}.accessibilityLabel(s.tr("照片","Photo"))
                        }
                    }
                }.padding(.vertical,4)
            }.frame(maxHeight:.infinity)
            HStack {
                if !isNew {IconKey("trash",s.tr("删除","Delete"),15){showDelete=true}}
                Spacer()
                if fetching {ProgressView().controlSize(.small)}
                Button{save()}label:{Glyph("checkmark",17,.semibold).foregroundStyle(.white).frame(width:41,height:41).background(ready ? Color.ink:Color.sub,in:Circle())}.disabled(!ready).accessibilityLabel(s.tr("保存","Save"))
            }
        }.quickLookPreview($preview)
        .onAppear {
            if isNew && tool.amount && price.isEmpty{price=s.seedPrice}
            regimen=record.regimen ?? ""
            if let amount=record.paid{paidText=money(amount);shared=true}
            due=record.due != nil
            next=record.due ?? shiftDay(s.now,1);cycle=record.renewal ?? 1
        }
        .onChange(of:image){_,value in
            guard let value else{return}
            fetching=true
            Task{
                defer{fetching=false}
                if let data=try? await value.loadTransferable(type:Data.self),let jpeg=LocalFiles.jpeg(data){chosen=jpeg}
                else {s.error=s.tr("无法读取图片","Unable to read image")}
            }
        }
        .fileImporter(isPresented:$importing,allowedContentTypes:f.desk=="video" ? [.movie]:[.pdf,.plainText,.image]){r in
            do {attachment=try r.get()}catch{s.error=error.localizedDescription}
        }
        .confirmationDialog(s.tr("删除这条记录？","Delete entry?"),isPresented:$showDelete,titleVisibility:.visible){
            Button(s.tr("删除","Delete"),role:.destructive){s.removeRecord(record);s.panel=nil}
        }
    }
    var clipMode:some View{
        let options=["link","video","material","board"]
        return ToolModes(titles:options.map{Desk.named($0).title(s.en)},choice:Binding(get:{options.firstIndex(of:f.desk) ?? 0},set:{f.desk=options[$0]})).disabled(f.attachment != nil || attachment != nil)
    }
    @ViewBuilder var clipFields:some View{
        HStack{
            field("链接","Link",$f.url,2)
            if let link=WebClip.parse(f.url){
                IconKey("arrow.down.circle",s.tr("联网获取预览","Fetch preview online"),18){loadPreview(link)}.disabled(fetching)
            }
        }
        if f.desk=="video" {field("时间点","Timestamp",$f.marker,2)}
    }
    @ViewBuilder var extras:some View {
        if tool.isPerson {
            field("关系或圈子","Relationship or circle",$f.tag)
            if f.desk=="profile" {
                ToolModes(titles:s.en ? ["Close","Friends","Outer"]:["亲近","熟悉","外围"],choice:$f.closeness)
            }
        } else if tool.room != .finance {
            field("标签","Tags",$f.tag)
        }
        if ["visit","closet","borrow","stock","shelf","outfit"].contains(f.desk) || [.clips,.places].contains(tool.room){
            field(tool.room == .things ? "位置":"地点","Place",$f.place)
        }
        if [.clips,.wish,.places,.pages].contains(tool.room) || ["outfit","borrow","loan"].contains(f.desk){
            field("和谁","With",$record.person)
        }
        if tool.amount {HStack(alignment:.firstTextBaseline,spacing:6){
            Text("¥").font(.system(size:17,weight:.medium))
            TextField("0.00",text:$price).textFieldStyle(.plain).font(.system(size:26,weight:.medium)).monospacedDigit().accessibilityLabel(s.tr("金额","Amount"))
            if shared{Text(s.tr("我的份额","My share")).font(.system(size:12.5)).foregroundStyle(Color.sub)}
        }.padding(.bottom,17)}
        if tool.room == .wish {
            ToolModes(titles:s.en ? ["Wish","Maybe","Let go","Done"]:["心动","考虑中","放下了","实现了"],choice:Binding(get:{record.done ? 3:record.stage ?? 0},set:{n in
                record.stage=n;record.done=n==3;record.completed=n==3 ? Date():nil
            }))
            if f.desk=="buy" && record.done {
                if !s.book.entries.contains(where:{$0.link==record.id && $0.file?.desk=="closet"}) {
                    Toggle(s.tr("放进衣柜","Add to wardrobe"),isOn:$sendCloset).toggleStyle(PaperToggle())
                }
                if cents != nil && !s.book.entries.contains(where:{$0.link==record.id && $0.kind == .expense}){
                    Toggle(s.tr("记入支出","Log expense"),isOn:$sendLedger).toggleStyle(PaperToggle())
                }
            }
        }
        if tool.toggle {
            Toggle(f.desk=="want" ? s.tr("认识了","Met"):f.desk=="borrow" ? s.tr("已归还","Returned"):s.tr("已完成","Done"),isOn:$record.done).toggleStyle(PaperToggle())
        }
        if f.desk=="closet" {
            let uses=f.wears ?? []
            let today=uses.contains{sameDay($0,s.now)}
            HStack{
                Button{f.wears=today ? uses.filter{!sameDay($0,s.now)}:uses+[s.now]}label:{
                    Label(s.tr("今天穿了","Wore today"),systemImage:today ? "checkmark.circle.fill":"circle")
                }
                Spacer()
                Text("\(uses.count)"+s.tr(" 次"," wears"))
                if let cents,!uses.isEmpty {Text("¥"+money(cents/uses.count)+s.tr("/次"," / wear"))}
            }.font(.system(size:12.5)).frame(height:36)
        }
    }
    @ViewBuilder var specialized:some View{
        if f.desk=="expense"{
            field("类别","Category",$f.tag)
            Toggle(s.tr("我先垫付","I paid for others"),isOn:$shared).toggleStyle(PaperToggle())
            if shared{
                field("实际付款","Total paid",$paidText)
                field("和谁","With",$record.person)
                if let a=validPrice(paidText),let cents,a>=cents{
                    HStack{Text(s.tr("对方份额  ¥ ","Their share  ¥ ")+money(a-cents));Spacer()
                        Toggle(s.tr("已收回","Repaid"),isOn:Binding(get:{record.settled==true},set:{record.settled=$0})).toggleStyle(PaperToggle()).fixedSize()
                    }.font(.system(size:13))
                }
            }
        }
        if f.desk=="location"{field("放在哪里","Location",$record.person)}
        if f.desk=="symptom" || f.desk=="medicine"{field(f.desk=="symptom" ? "用药":"用量与单位",f.desk=="symptom" ? "Medication":"Amount",$regimen,2)}
        if f.desk.isMedia{
            field(f.desk=="reading" ? "页码":"时间点",f.desk=="reading" ? "Page":"Timestamp",$f.marker)
            Toggle(s.tr("已完成","Finished"),isOn:$record.done).toggleStyle(PaperToggle())
        }
        if f.desk=="subscription" || f.desk=="doctor" || f.desk=="trip"{
            Toggle(f.desk=="subscription" ? s.tr("下次续费","Next renewal"):s.tr("预约时间","Appointment"),isOn:$due).toggleStyle(PaperToggle())
            if due {
                PaperDate(date:$next)
                if f.desk=="subscription"{
                    ToolModes(titles:[s.tr("单次","Once"),s.tr("每月","Monthly"),s.tr("每年","Yearly")],choice:Binding(get:{[0,1,12].firstIndex(of:cycle) ?? 0},set:{cycle=[0,1,12][$0]}))
                    Button(s.tr("顺延一次","Advance once")){next=Calendar.current.date(byAdding:.month,value:max(1,cycle),to:next) ?? next}.disabled(cycle==0)
                }
            }
        }
    }
    func loadPreview(_ link:WebClip){
        fetching=true
        Task{
            defer{fetching=false}
            do{
                let provider=LPMetadataProvider();provider.timeout=8
                let meta=try await provider.startFetchingMetadata(for:link.url)
                if let title=meta.title,!title.isEmpty && (editorText.isEmpty || editorText==link.url.host) {editorText=title}
                if let image=meta.imageProvider,let type=image.registeredTypeIdentifiers.first{
                    let data:Data?=await withCheckedContinuation {c in
                        image.loadDataRepresentation(forTypeIdentifier:type){data,_ in c.resume(returning:data)}
                    }
                    if let data,let jpg=LocalFiles.jpeg(data){chosen=jpg}
                }
                if chosen==nil && meta.title==nil{s.error=s.tr("未取到封面，可以保存链接。","No cover. You can keep the link.")}
            } catch {s.error=s.tr("未取到预览，可以保存链接。","No preview. You can keep the link.")}
        }
    }
    func save(){
        guard ready else{return}
        var m=record
        var detail=f
        m.person=m.person.clean;detail.peer=detail.peer.clean
        var name=editorText.clean
        if tool.isPerson {m.person=name}
        if f.desk=="profile",let previous=s.item(m.id),previous.person.folded != name.folded,s.names.contains(where:{$0.folded==name.folded}) {
            s.error=s.tr("已有人使用这个名字。","That name is taken.");return
        }
        if tool.room == .clips,let link=WebClip.parse(f.url){detail.url=link.url.absoluteString;if name.isEmpty{name=link.title}}
        if name.isEmpty {name=tool.peer ? m.person+" ↔ "+detail.peer:attachment?.deletingPathExtension().lastPathComponent ?? tool.title(s.en)}
        if name != m.display(s.en){m.text=name;m.english=nil}
        if tool.amount {m.cents=cents}
        if f.desk=="expense"{m.paid=shared ? validPrice(paidText):nil;if shared{m.person=s.canon(m.person)}else{m.settled=nil;m.person=""}}
        if f.desk=="symptom" || f.desk=="medicine"{m.regimen=regimen.clean.isEmpty ? nil:regimen.clean}
        if f.desk=="subscription" || f.desk=="doctor" || f.desk=="trip"{m.due=due ? next:nil;m.renewal=cycle}
        if f.desk=="therapy"{m.privateNote=true}
        if isNew && s.quickSource != nil && tool.room == .care {m.restricted=true}
        m.file=detail
        if let existing=s.existing(m){s.error=s.tr("已经有这条了。","Already saved.")+" "+existing.text.brief();return}
        do{
            if let chosen {detail.photo=try s.files.add(chosen)}
            if let attachment {detail.attachment=try s.files.copy(attachment)}
        }catch{s.error=error.localizedDescription;return}
        m.file=detail
        if f.desk=="want" && m.done {
            if s.profile(m.person)==nil {m.file?.desk="profile";m.completed=s.now;m.done=false}
        }
        let old=s.item(m.id)
        s.saveRecord(m)
        if m.done && f.desk=="buy" && s.error==nil {
            s.fulfill(m,closet:sendCloset,ledger:sendLedger)
        }
        guard s.error==nil else{return}
        s.cleanMedia(old)
        s.back()
        s.didCommit(m,isNew:isNew)
    }
}
extension Store{
    func removeRecord(_ m:Item){
        book.entries.removeAll{$0.id==m.id}
        if error==nil {cleanMedia(m)}
    }
    func cleanMedia(_ m:Item?){
        guard let file=m?.file else{return}
        for name in [file.photo,file.attachment].compactMap({$0}){
            guard UUID(uuidString:(name as NSString).deletingPathExtension) != nil,
                  !book.entries.contains(where:{$0.file?.photo==name || $0.file?.attachment==name}),
                  let path=files.url(name) else{continue}
            try? FileManager.default.removeItem(at:path)
        }
    }
}
