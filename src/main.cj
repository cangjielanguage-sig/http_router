package opencj::http_router

import std.collection.*

// main(): Int64 {
//     let rootMap = HashMap<HttpMethod, Node<DefaultHandler>>()

//     registerHandler(rootMap, HttpMethod.GET, "/", index)
//     registerHandler(rootMap, HttpMethod.GET, "/readme", readme)
//     registerHandler(rootMap, HttpMethod.POST, "/hello/:name", hello)
//     registerHandler(rootMap, HttpMethod.POST, "/file/upload/image", upload)

//     for ((m, r) in rootMap) {
//         println("=== ${m} ===")
//         dump(r)
//     }

//     getHandler(rootMap, HttpMethod.GET, "/")?()
//     getHandler(rootMap, HttpMethod.GET, "/readme")?()
//     getHandler(rootMap, HttpMethod.POST, "/hello/changeden")?()
//     getHandler(rootMap, HttpMethod.POST, "/file/upload/image")?()

//     return 0
// }

enum HttpMethod <: Hashable & Equatable<HttpMethod> & ToString {
    | GET
    | POST
    | PUT

    public func hashCode(): Int64 {
        match (this) {
            case GET => 1
            case POST => 2
            case PUT => 3
        }
    }

    public func toString(): String {
        match (this) {
            case GET => "GET"
            case POST => "POST"
            case PUT => "PUT"
        }
    }

    public operator func ==(that: HttpMethod): Bool {
        match ((this, that)) {
            case (GET, GET) => true
            case (POST, POST) => true
            case (PUT, PUT) => true
            case _ => false
        }
    }

    public operator func !=(that: HttpMethod): Bool {
        return !(this == that)
    }
}

func registerHandler(rootMap: HashMap<HttpMethod, Node<DefaultHandler>>, method: HttpMethod, path: String,
    h: DefaultHandler): Unit {
    if (!rootMap.contains(method)) {
        rootMap[method] = Node<DefaultHandler>()
    }
    rootMap[method].addHandler(path, h)
}

func getHandler(rootMap: HashMap<HttpMethod, Node<DefaultHandler>>, method: HttpMethod, path: String): ?DefaultHandler {
    if (rootMap.contains(method)) {
        let (handler, _) = rootMap[method].getHandler(path, getDefaultValueSetter("default"))
        return handler
    }
    None
}

func getDefaultValueSetter(route: String): RouterValueSetter {
    {
        key, value => println("[${route}] key: ${key} , value: ${value}")
    }
}

type DefaultHandler = () -> Unit

func index() {
    println("index")
}

func readme() {
    println("readme")
}

func hello() {
    println("hello")
}

func upload() {
    println("upload")
}
