import Foundation
#if canImport(llama) && !targetEnvironment(simulator)
import llama
import Metal
#endif

// Only plain text can leave this actor. Model output never executes application actions.
actor OnDevice {
    static let main=OnDevice()
    enum Failure:Error {case missing,load,decode,empty}
    #if canImport(llama) && !targetEnvironment(simulator)
    private var model:OpaquePointer?
    private var context:OpaquePointer?
    private var loaded=false
    private var cached=[llama_token]()
    private var idle:Task<Void,Never>?
    private func releaseLater(){
        idle?.cancel()
        idle=Task { [weak self] in
            try? await Task.sleep(nanoseconds:120_000_000_000)
            if !Task.isCancelled {await self?.releaseIfIdle()}
        }
    }
    private func releaseIfIdle(){if !Task.isCancelled {unload()}}
    private func unload(){
        if let context {llama_free(context)}
        if let model {llama_model_free(model)}
        context=nil;model=nil;cached=[]
    }
    private func prepare(_ url:URL)throws {
        guard model==nil else{return}
        if !loaded {llama_backend_init();loaded=true}
        var params=llama_model_default_params()
        let cpu=MTLCreateSystemDefaultDevice()==nil || ProcessInfo.processInfo.environment["LIFE_CPU"]=="1"
        params.n_gpu_layers=cpu ? 0:99
        params.use_extra_bufts=false
        var devices=[OpaquePointer?](repeating:nil,count:1)
        let pointer=devices.withUnsafeMutableBufferPointer{ buf -> OpaquePointer? in
            if cpu {params.devices=buf.baseAddress}
            return llama_model_load_from_file(url.path,params)
        }
        guard let m=pointer else{throw Failure.load}
        var config=llama_context_default_params()
        if cpu {config.offload_kqv=false;config.op_offload=false}
        config.n_ctx=2048;config.n_batch=256;config.n_ubatch=256
        config.n_threads=4;config.n_threads_batch=4
        guard let ctx=llama_init_from_model(m,config) else{llama_model_free(m);throw Failure.load}
        model=m;context=ctx
    }
    #endif
    func close(){
        #if canImport(llama) && !targetEnvironment(simulator)
        idle?.cancel();idle=nil;unload()
        #endif
    }
    func warm(file:URL?=nil){
        #if canImport(llama) && !targetEnvironment(simulator)
        guard !Task.isCancelled,model==nil,let url=file ?? Bundle.main.url(forResource:"Qwen",withExtension:"gguf") else{return}
        try? prepare(url)
        releaseLater()
        #endif
    }
    static var available:Bool {
        #if canImport(llama) && !targetEnvironment(simulator)
        return Bundle.main.url(forResource:"Qwen",withExtension:"gguf") != nil
        #else
        return false
        #endif
    }
    func generate(_ prompt:String,file:URL?=nil,progress:(@Sendable (String)->Void)?=nil) throws ->String {
        #if canImport(llama) && !targetEnvironment(simulator)
        guard let path=file ?? Bundle.main.url(forResource:"Qwen",withExtension:"gguf") else{throw Failure.missing}
        try Task.checkCancellation()
        try prepare(path)
        defer {releaseLater()}
        try Task.checkCancellation()
        guard let ctx=context,let model,let vocab=llama_model_get_vocab(model) else{throw Failure.load}

        var tokens=[llama_token](repeating:0,count:1800)
        let count=Int(llama_tokenize(vocab,prompt,Int32(prompt.utf8.count),&tokens,1800,false,true))
        guard count>0,count<=1800 else{throw Failure.decode}
        guard let sampler=llama_sampler_chain_init(llama_sampler_chain_default_params()) else{throw Failure.load}
        defer {llama_sampler_free(sampler)}
        llama_sampler_chain_add(sampler,llama_sampler_init_top_k(24))
        llama_sampler_chain_add(sampler,llama_sampler_init_penalties(llama_vocab_n_tokens(vocab),64,1.09,0,0))
        llama_sampler_chain_add(sampler,llama_sampler_init_top_p(0.88,1))
        llama_sampler_chain_add(sampler,llama_sampler_init_temp(0.52))
        llama_sampler_chain_add(sampler,llama_sampler_init_dist(UInt32.random(in:1...9999999)))
        func decode(_ input:inout [llama_token])throws {
            try Task.checkCancellation()
            let status=input.withUnsafeMutableBufferPointer {p in
                llama_decode(ctx,llama_batch_get_one(p.baseAddress,Int32(p.count)))
            }
            if status != 0 {throw Failure.decode}
        }
        let memory=llama_get_memory(ctx)
        var prefix=0
        while prefix<min(count-1,cached.count),cached[prefix]==tokens[prefix]{prefix+=1}
        if prefix==0 || !llama_memory_seq_rm(memory,0,Int32(prefix),-1) {
            llama_memory_clear(memory,true);prefix=0
        }
        cached=[]
        for n in stride(from:prefix,to:count,by:256) {
            var block=Array(tokens[n..<min(count,n+256)])
            try decode(&block)
        }
        cached=Array(tokens.prefix(count))
        var shown=0
        var last=Date.distantPast
        var bytes=[UInt8]()
        for _ in 0..<156 {
            try Task.checkCancellation()
            let token=llama_sampler_sample(sampler,ctx,-1)
            if llama_vocab_is_eog(vocab,token) {break}
            var buf=[CChar](repeating:0,count:256)
            let size=Int(llama_token_to_piece(vocab,token,&buf,256,0,true))
            guard size>=0 && size<=256 else{break}
            bytes.append(contentsOf:buf.prefix(size).map{UInt8(bitPattern:$0)})
            if let text=String(bytes:bytes,encoding:.utf8),text.count>=shown+2,!text.contains("<"),
               Date().timeIntervalSince(last)>0.08 {
                progress?(text);last=Date();shown=text.count
            }
            if bytes.count>200,let line=String(bytes:bytes,encoding:.utf8),let c=line.last,"。！？!?\n".contains(c) {break}
            var next=[token];try decode(&next)
        }
        let full=String(decoding:bytes,as:UTF8.self)
        let clean=(full.components(separatedBy:"</think>").last ?? "").components(separatedBy:"<|").first?.trimmingCharacters(in:.whitespacesAndNewlines) ?? ""
        guard !clean.isEmpty && !clean.contains("<think>") else {throw Failure.empty}
        return clean
        #else
        throw Failure.missing
        #endif
    }
}
