package opencj::http_router

func min(a: Int64, b: Int64): Int64 {
    if (a <= b) {
        return a
    }
    return b
}

func countParams(path: String): UInt8 {
    var n = 0
    for (i in 0..path.size) {
        if (path[i] != b':' && path[i] != b'*') {
            continue
        }
        n++
    }
    if (n >= 255) {
        return 255
    }
    return UInt8(n)
}

public func dump<T>(node: Node<T>): Unit {
    dump(node, 1)
}

public func dump<T>(node: Node<T>, level: Int64): Unit {
    println("${"-"*level} ${node.path} ${node.nodeType}")
    for (n in node.children) {
        dump(n, level + 1)
    }
}
