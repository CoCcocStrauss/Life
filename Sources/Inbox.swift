import SwiftUI
import PhotosUI
import Vision
#if os(iOS)
import AppIntents
import UIKit
struct ImportConversationIntent:AppIntent {
    static var title:LocalizedStringResource="交给 Master 整理"
    static var openAppWhenRun:Bool=true
    @Parameter(title:"内容") var content:String
    func perform() async throws -> some IntentResult {
        try await MainActor.run {
            let data=Data(content.utf8)
            let folder=try FileManager.default.url(for:.cachesDirectory,in:.userDomainMask,appropriateFor:nil,create:true)
            let personal = UserDefaults.standard.object(forKey: SpaceSelection.key) as? Bool ?? true
            try data.write(to:folder.appendingPathComponent(personal ? "incoming-master-personal.txt" : "incoming-master.txt"),options:[.atomic,.completeFileProtection])
            NotificationCenter.default.post(name:Notification.Name("LifeIncoming"),object:nil)
        }
        return .result()
    }
}
#else
import AppKit
#endif

struct ImportLine:Identifiable {
    let id=UUID()
    var picked:Bool
    var title:String
    var date:Date
    var time:String
}
enum ClipText {
    static func parse(_ raw:String,_ now:Date,_ mood:Bool)->[ImportLine] {
        var seen=Set<String>()
        return raw.split(whereSeparator:\.isNewline).compactMap{entry in
            var text=String(entry).clean
            if text.match(#"^\s*(\d{1,2}:\d\d|\d{4}[-/]\d\d?[-/]\d\d?|以下是.*聊天记录|.*聊天记录如下|.* \d\d?:\d\d(:\d\d)?)\s*$"#) != nil {return nil}
            text=text.dropPattern(#"^\s*(?:\[?\d{1,2}:\d{2}\]?\s*)?(?:(?:[^:：\d\n]{1,15})\s*[：:]\s*)?(?:(?:\d{1,2}[、.)]|[-•])\s*)?"#)
            if text.isEmpty || ["好的","好","收到","嗯","ok","okey","谢谢","知道了","[图片]","[表情]"].contains(text.speech) {return nil}
            let moment=Moment(text,now:now)
            let title=mood ? text:moment.rest.dropPattern(#"^(?:麻烦大家|请大家|请|记得|麻烦你|大家记得|@所有人|之前|前|\s)+"#)
            guard !title.isEmpty,seen.insert(text).inserted else{return nil}
            let task=moment.clock != nil || text.speech.hasAny(["交","填","回复","参加","带上","打印","整理","报名","签字","取件","预约","写完","买","完成","上课","带上","准备","别忘","记得","提交","发送","面试","开会","截止","出席","回信","submit","send","bring","meeting","please"])
            return ImportLine(picked:!mood && !moment.invalid && task && !text.hasAny(["好累","心情","已交","不用","取消","不必","不要","已完成","已提交","不用了","无需"]),title:title,date:moment.date ?? now,time:moment.clock ?? "")
        }
    }
    static func recognize(_ data:Data) async throws -> String {
        try await Task.detached(priority:.userInitiated){
            let request=VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.recognitionLanguages=["zh-Hans","en-US"]
            request.usesLanguageCorrection=true
            try VNImageRequestHandler(data:data,options:[:]).perform([request])
            return (request.results ?? []).compactMap{$0.topCandidates(1).first?.string}.joined(separator:"\n")
        }.value
    }
}
extension Store {
    func incoming(){
        guard inUse, !storageFailed else { return }
        #if os(iOS)
        guard let folder=FileManager.default.urls(for:.cachesDirectory,in:.userDomainMask).first else{return}
        let file=folder.appendingPathComponent(personal ? "incoming-master-personal.txt" : "incoming-master.txt")
        guard let data=try? String(contentsOf:file,encoding:.utf8),!data.isEmpty else{return}
        if !data.contains("\n") && WebClip.parse(data) != nil {
            tab=0;panel = .entry("link",nil,data)
            try? FileManager.default.removeItem(at:file)
            return
        }
        clip=data
        try? FileManager.default.removeItem(at:file)
        tab=0;panel = .capture
        #endif
    }
    func saveClip(_ rows:[ImportLine],mood:Bool,track:UUID?){
        var b=book
        var count=0
        let kind:Kind=mood ? .mood:.task
        for row in rows where row.picked && !row.title.clean.isEmpty {
            let exists=b.entries.contains{m in m.text==row.title.clean && m.kind==kind && m.track==track && sameDay(m.day ?? m.date,mood ? now:row.date) && m.time==(mood ? "":row.time)}
            if exists {continue}
            b.entries.append(Item(kind:kind,text:row.title.clean,time:mood ? "":row.time,mine:true,track:track,planned:mood ? nil:row.date))
            count+=1
        }
        book=b;clip="";panel=nil;tab=0
        let text=count==0 ? "这几条已经有了，没重复添加。":"收好了，\(count) 条\(kind.title(false))。"
        respond(text,count==0 ? "Already saved. No duplicates.":"Saved \(count) to \(kind.title(true)).",Dialogue(),buttons:mood ? []:["plan"])
    }
}
struct InboxCapture:View {
    @EnvironmentObject var s:Store
    @State private var mode=0
    @State private var picked:PhotosPickerItem?
    @State private var processing=false
    @State private var rows=[ImportLine]()
    @State private var preview=false
    @State private var track:UUID?
    var mood:Bool {mode==1}
    var body:some View {
        VStack(alignment:.leading,spacing:12) {
            HStack{
                ChoiceBar(options:s.en ? ["Tasks","Mood"]:["待办","心情"],index:$mode).disabled(preview)
                Spacer();TrackChoice(id:$track)
            }
            if preview {
                ScrollView {
                    LazyVStack(spacing:10){
                        ForEach($rows){$r in
                            HStack(alignment:.top,spacing:5){
                                Button {r.picked.toggle()} label:{Glyph(r.picked ? "checkmark.circle.fill":"circle",17).frame(width:30,height:34)}
                                VStack(alignment:.leading,spacing:6){
                                    TextField("",text:$r.title,axis:.vertical).textFieldStyle(.plain).lineLimit(1...6).frame(minHeight:34)
                                    if !mood {
                                        HStack {
                                            DatePicker("",selection:$r.date,displayedComponents:.date).labelsHidden().datePickerStyle(.compact)
                                            TextField("HH:mm",text:$r.time).textFieldStyle(.plain).frame(width:62)
                                        }.font(.system(size:12))
                                    }
                                }
                            }
                            Divider()
                        }
                    }
                }.frame(idealHeight:255,maxHeight:340)
            } else {
                TextField(s.tr("聊天记录","Messages"),text:$s.clip,axis:.vertical).lineLimit(5...10).lifeField()
            }
            HStack {
                if preview {
                    IconKey("chevron.left",s.tr("返回","Back")){preview=false}
                    Spacer()
                    let chosen=rows.filter{$0.picked && !$0.title.clean.isEmpty}
                    Text(String(chosen.count)).monospacedDigit()
                    IconKey("checkmark.circle.fill",s.tr("存入","Save"),24){s.saveClip(rows,mood:mood,track:track)}
                        .disabled(chosen.isEmpty || (!mood && chosen.contains{!$0.time.isEmpty && $0.time.match(#"^([01]?[0-9]|2[0-3]):[0-5][0-9]$"#)==nil}))
                } else {
                    #if os(macOS)
                    IconKey("doc.on.clipboard",s.tr("粘贴","Paste")){
                        if let t=NSPasteboard.general.string(forType:.string){s.clip=t}
                        else if let bytes=NSPasteboard.general.data(forType:.png) ?? NSPasteboard.general.data(forType:.tiff){read(bytes)}
                    }
                    #else
                    PasteButton(payloadType:String.self){lines in s.clip=lines.joined(separator:"\n")}.labelStyle(.iconOnly)
                    #endif
                    PhotosPicker(selection:$picked,matching:.images){Glyph("photo",19).frame(width:41,height:40)}.accessibilityLabel(s.tr("截图","Screenshot"))
                        .onChange(of:picked){_,v in Task{if let data=try? await v?.loadTransferable(type:Data.self){read(data)}}}
                    if processing {ProgressView().controlSize(.small)}
                    Spacer()
                    IconKey("arrow.right.circle.fill",s.tr("整理","Review"),24){
                        rows=ClipText.parse(s.clip,s.now,mood)
                        if !rows.isEmpty {preview=true}
                        else {s.error=s.tr("没有可整理的文字","No text found")}
                    }.disabled(processing || s.clip.clean.isEmpty)
                }
            }
        }
    }
    func read(_ data:Data){
        processing=true
        Task {
            defer {processing=false}
            do {
                let result=try await ClipText.recognize(data)
                if result.isEmpty {s.error=s.tr("没识别到文字","No text found")}
                else {s.clip+=(s.clip.isEmpty ? "":"\n")+result}
            } catch {s.error=error.localizedDescription}
        }
    }
}
