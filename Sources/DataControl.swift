import SwiftUI
#if os(iOS)
import UserNotifications
#endif

// Only the files owned by a Life space may be erased. The demo root is
// also the parent of Personal. Never recursively delete a space root.
enum LocalReset {
    enum Problem:Error { case invalidLocation }
    static func blank() -> Book {
        var b=Book.personal()
        b.rules=[]
        b.cloudOptIn=false
        return b
    }
    static func folders(at db:URL,personal:Bool,both:Bool)throws->[(Bool,URL)] {
        let fm=FileManager.default
        let dir=db.deletingLastPathComponent()
        guard db.isFileURL,db.lastPathComponent=="preview-v3.json",
              (!personal || dir.lastPathComponent=="Personal") else {throw Problem.invalidLocation}
        let base=personal ? dir.deletingLastPathComponent():dir
        guard base.pathComponents.count>2 else{throw Problem.invalidLocation}
        let spaces=both ? [personal,!personal]:[personal]
        return try spaces.map{flag in
            let folder=flag ? base.appendingPathComponent("Personal",isDirectory:true):base
            for part in [base,folder] {
                if (try? fm.destinationOfSymbolicLink(atPath:part.path)) != nil {throw Problem.invalidLocation}
            }
            try fm.createDirectory(at:folder,withIntermediateDirectories:true)
            let target=folder.appendingPathComponent("preview-v3.json")
            var isDir:ObjCBool=false
            if fm.fileExists(atPath:target.path,isDirectory:&isDir),isDir.boolValue {throw Problem.invalidLocation}
            return (flag,folder)
        }
    }
    static func replace(_ folder:URL)throws{
        let bytes=try JSONEncoder().encode(blank())
        let target=folder.appendingPathComponent("preview-v3.json")
        #if os(iOS)
        try bytes.write(to:target,options:[.atomic,.completeFileProtection])
        #else
        try bytes.write(to:target,options:.atomic)
        #endif
    }
    static func clean(_ folder:URL,personal:Bool,cache:URL?,removeKey:(Bool,MasterKey.Service)throws->Void)->Bool {
        var ok=true
        var paths=["preview-v1.json","preview-v2.json","LifeMedia"].map{folder.appendingPathComponent($0)}
        if let cache {paths.append(cache.appendingPathComponent(personal ? "incoming-master-personal.txt":"incoming-master.txt"))}
        for path in paths {
            do {try FileManager.default.removeItem(at:path)}
            catch let error as CocoaError where error.code == .fileNoSuchFile {}
            catch {ok=false}
        }
        for service in [MasterKey.Service.deepseek,.tavily] {
            do {try removeKey(personal,service)} catch {ok=false}
        }
        return ok
    }
}

extension Store {
    func eraseCurrentData(both:Bool) {
        #if VERIFY
        eraseSpaces(both:both,cache:nil,removeKey:{_,_ in})
        #else
        #if os(iOS)
        let cache=FileManager.default.urls(for:.cachesDirectory,in:.userDomainMask).first
        #else
        let cache:URL?=nil
        #endif
        eraseSpaces(both:both,cache:cache){space,service in try MasterKey.commit(nil,space:space,service:service)}
        #endif
    }

    func eraseSpaces(both:Bool,cache:URL?,removeKey:(Bool,MasterKey.Service)throws->Void){
        guard inUse,let url,!storageFailed,eraseReport==nil else{return}
        let report=tr("已清空。","Data erased.")
        let partial=tr("部分数据或密钥未能清除，请检查后重试。","Some data or keys could not be erased. Check the spaces and retry.")
        var replaced=false
        do {
            let targets=try LocalReset.folders(at:url,personal:personal,both:both)
            var complete=true
            for (flag,dir) in targets {
                // A durable empty current file prevents legacy migration and
                // sample seeding from bringing records back on next launch.
                try LocalReset.replace(dir)
                if !replaced {
                    replaced=true
                    leaveSpace()
                    book=LocalReset.blank()
                    composer="";fragment="";clip="";undoSaved=nil
                    atlasConversation=AtlasConversation();panel=nil
                    #if os(iOS)
                    let center=UNUserNotificationCenter.current()
                    if both {
                        center.removeAllPendingNotificationRequests()
                        center.removeAllDeliveredNotifications()
                    } else {
                        let ids=(0..<60).map{alertPrefix+String($0)}+["focus"]
                        center.removeDeliveredNotifications(withIdentifiers:ids)
                    }
                    #endif
                }
                if !LocalReset.clean(dir,personal:flag,cache:cache,removeKey:removeKey){complete=false}
            }
            eraseReport=complete ? report:partial
        } catch {
            if replaced {eraseReport=partial}
            else {self.error=tr("无法清空，原记录已保留。","Couldn’t erase. Original records kept.")}
        }
    }
}

struct EraseHome:View {
    @EnvironmentObject var s:Store
    @State private var both=false
    @State private var confirmation=""
    @State private var confirming=false
    @State private var running=false
    private var token:String {s.en ? "ERASE":"清空"}
    private var space:String {s.personal ? s.tr("个人空间","Personal space"):s.tr("示例空间","Sample space")}
    private var scope:String {both ? s.tr("个人和示例两个空间","Both spaces"):space}
    var body:some View{
        ScrollView{
            VStack(alignment:.leading,spacing:21){
                Text(s.tr("这台设备","This device")).font(.system(size:12)).foregroundStyle(Color.sub)
                ForEach([false,true],id:\.self){all in
                    Button{both=all;confirmation=""}label:{
                        HStack{
                            Text(all ? s.tr("两个空间","Both spaces"):space)
                            Spacer()
                            Glyph(both==all ? "checkmark.circle.fill":"circle",18)
                        }.frame(minHeight:31).contentShape(Rectangle())
                    }
                }
                Text(s.tr("聊天、记录、附件、知识库、偏好和 API 密钥将永久删除。已导出的文件和其他设备不受影响。","Permanently removes chats, records, attachments, knowledge, settings and API keys. Exports and other devices are unaffected."))
                    .font(.system(size:13)).foregroundStyle(Color.sub).lineSpacing(4).fixedSize(horizontal:false,vertical:true)
                TextField(s.tr("输入「清空」","Type ERASE"),text:$confirmation)
                    .textFieldStyle(.plain).padding(12).background(Color.fog,in:RoundedRectangle(cornerRadius:13))
                Button(role:.destructive){confirming=true}label:{
                    Text(s.tr("永久清空","Erase permanently")).fontWeight(.medium).frame(maxWidth:.infinity,minHeight:44)
                }.disabled(confirmation.clean != token || running || s.url==nil)
            }.padding(.vertical,26)
        }.buttonStyle(.plain).font(.system(size:14))
        .alert(s.tr("永久清空\(scope)？","Permanently erase \(scope)?"),isPresented:$confirming){
            Button(s.tr("取消","Cancel"),role:.cancel){}
            Button(s.tr("清空","Erase"),role:.destructive){
                guard confirmation.clean==token,!running else{return}
                running=true;s.eraseCurrentData(both:both);running=false;confirmation=""
            }
        }message:{Text(s.tr("此操作无法撤销。","This can’t be undone."))}
    }
}
