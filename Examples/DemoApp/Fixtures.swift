import TraceDeck

enum Fixtures {
    static func load() {
        TraceDeck.recordHTTP(method:"GET",url:"https://example.test/v1/profile",status:503,seconds:1.24,requestID:"test-a",gateway:true,failure:"服务暂不可用")
        TraceDeck.recordHTTP(method:"GET",url:"https://example.test/v1/profile",status:200,seconds:1,requestID:"test-a",gateway:true,retry:true)
        TraceDeck.recordHTTP(method:"POST",url:"https://example.test/v1/summary/generate",status:200,seconds:0.382,requestID:"test-b",parameters:#"{"format":"brief"}"#,response:#"{"code":10023,"message":"额度不足","data":{"remaining":0,"required":1}}"#,failure:"额度不足 (10023)")
        TraceDeck.recordEvent("plan",userProperty:true,stage:.succeeded,parameters:#"{"plan":"free"}"#)
        TraceDeck.recordEvent("summary_click",stage:.failed,message:"上报超时")
        TraceDeck.recordEvent("summary_failed",stage:.succeeded,parameters:#"{"code":10023}"#)
        TraceDeck.recordWebSocket("session.start",direction:.up,category:.control,detail:"PCM")
        TraceDeck.recordWebSocket("ready",direction:.down,category:.event,detail:"就绪")
        TraceDeck.recordWebSocket("connection.timeout",direction:.system,category:.error,detail:"等待超时")
    }
}
