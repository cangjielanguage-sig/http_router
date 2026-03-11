package opencj::http_router

public class Node<T> {
    var path: String = ""
    var wildChild: Bool = false
    var nodeType: NodeType = NodeType.Static
    var maxParams: UInt8 = 0
    var indices: String = ""
    var children: Array<Node<T>> = []
    var handler: ?T = None
    var priority: UInt32 = 0

    public Node() {}

    // increments priority of the given child and reorders if necessary
    func incrementChildPrio(pos: Int): Int {
        let n = this
        n.children[pos].priority++
        let prio = n.children[pos].priority

        // adjust position (move to front)
        var newPos = pos
        while (newPos > 0 && n.children[newPos - 1].priority < prio) {
            // swap node positions
            let tmpN = n.children[newPos - 1]
            n.children[newPos - 1] = n.children[newPos]
            n.children[newPos] = tmpN

            newPos--
        }

        // build new index char string
        if (newPos != pos) {
            n.indices = n.indices[..newPos] + // unchanged prefix, might be empty
                n.indices[pos..pos + 1] + // the index char we move
                n.indices[newPos..pos] + n.indices[pos + 1..] // rest without char at 'pos'
        }

        return newPos
    }

    public func addHandler(_path: String, handler: T): Unit {
        var n = this
        let fullPath = _path
        var path = _path
        n.priority++
        var numParams = countParams(path)

        if (len(n.path) > 0 || len(n.children) > 0) {
            while (let Some((_path, _numParams, _n)) <- addHandlerWalk(path, handler, numParams, fullPath, n)) {
                (path, numParams, n) = (_path, _numParams, _n)
            }
        } else { // Empty tree
            n.insertChild(numParams, path, fullPath, handler)
            n.nodeType = NodeType.Root
        }
    }

    func addHandlerWalk(_path: String, handler: T, _numParams: UInt8, fullPath: String, _n: Node<T>): ?(String, UInt8, 
        Node<T>) {
        var path = _path
        var numParams = _numParams
        var n = _n

        while (true) {
            // Update maxParams of the current node
            if (numParams > n.maxParams) {
                n.maxParams = numParams
            }

            // Find the longest common prefix.
            // This also implies that the common prefix contains no ':' or '*'
            // since the existing key can't contain those chars.
            var i = 0
            let max = min(len(path), len(n.path))
            while (i < max && path[i] == n.path[i]) {
                i++
            }

            // Split edge
            if (i < len(n.path)) {
                let child = Node<T>()
                child.path = n.path[i..]
                child.wildChild = n.wildChild
                child.nodeType = NodeType.Static
                child.children = n.children
                child.indices = n.indices
                child.handler = n.handler
                child.priority = n.priority - 1

                // Update maxParams (max of all children)
                for (i in 0..child.children.size) {
                    if (child.children[i].maxParams > child.maxParams) {
                        child.maxParams = child.children[i].maxParams
                    }
                }

                n.children = [child]
                // []byte for proper unicode char conversion, see #65
                n.indices = String.fromUtf8([n.path[i]])
                n.path = path[..i]
                n.handler = None
                n.wildChild = false
            }

            // Make new node a child of this node
            if (i < len(path)) {
                path = path[i..]

                if (n.wildChild) {
                    n = n.children[0]
                    n.priority++

                    // Update maxParams of the child node
                    if (numParams > n.maxParams) {
                        n.maxParams = numParams
                    }
                    numParams--

                    // Check if the wildcard matches
                    if (len(path) >= len(n.path) && n.path == path[..len(n.path)] &&
                        // Check for longer wildcard, e.g. :name and :names
                        (len(n.path) >= len(path) ||
                        path[len(n.path)] == b'/')) {
                        return (path, numParams, n)
                    } else {
                        // Wildcard conflict
                        let pathSeg = path.split("/", 2)[0]
                        let prefix = fullPath[..(fullPath.indexOf(pathSeg) ?? 0)] + n.path
                        panic(
                            "'" + pathSeg + "' in new path '" + fullPath + "' conflicts with existing wildcard '" + n
                                .path + "' in existing prefix '" + prefix + "'")
                    }
                }

                let c = path[0]

                // slash after param
                if (n.nodeType == NodeType.Param && c == b'/' && len(n.children) == 1) {
                    n = n.children[0]
                    n.priority++
                    return (path, numParams, n)
                }

                // Check if a child with the next path byte exists
                for (i in 0..len(n.indices)) {
                    if (c == n.indices[i]) {
                        n = n.children[n.incrementChildPrio(i)]
                        return (path, numParams, n)
                    }
                }

                // Otherwise insert it
                if (c != b':' && c != b'*') {
                    // []byte for proper unicode char conversion, see #65
                    n.indices += String.fromUtf8([c])
                    let child = Node<T>()
                    child.maxParams = numParams
                    let newChildren = Array<Node<T>>(n.children.size + 1, repeat: child)
                    n.children.copyTo(newChildren, 0, 0, n.children.size)
                    n.children = newChildren
                    n.incrementChildPrio(len(n.indices) - 1)
                    n = child
                }
                n.insertChild(numParams, path, fullPath, handler)
                return None
            } else if (i == len(path)) { // Make node a (in-path) leaf
                if (n.handler.isSome()) {
                    panic("a handler is already registered for path '" + fullPath + "'")
                }
                n.handler = handler
            }
            return None
        }
        None
    }

    func insertChild(_numParams: UInt8, path: String, fullPath: String, handler: T) {
        var offset = 0
        var n = this
        var numParams = _numParams
        var i = 0
        let max = len(path)

        // find prefix until first wildcard (beginning with ':'' or '*'')
        while (numParams > 0) {
            let c = path[i]
            if (c != b':' && c != b'*') {
                i++
                continue
            }

            // find wildcard end (either '/' or path end)
            var end = i + 1
            while (end < max && path[end] != b'/') {
                match (path[end]) {
                    // the wildcard name must not contain ':' and '*'
                    case ':' | '*' => panic(
                        "only one wildcard per path segment is allowed, has: '" + path[i..] + "' in path '" + fullPath +
                            "'")
                    case _ => end++
                }
            }

            // check if this Node existing children which would be
            // unreachable if we insert the wildcard here
            if (len(n.children) > 0) {
                panic("wildcard route '" + path[i..end] + "' conflicts with existing children in path '" + fullPath + "'"
                )
            }

            // check if the wildcard has a name
            if (end - i < 2) {
                panic("wildcards must be named with a non-empty name in path '" + fullPath + "'")
            }

            if (c == b':') { // param
                // split path at the beginning of the wildcard
                if (i > 0) {
                    n.path = path[offset..i]
                    offset = i
                }

                var child = Node<T>()
                child.nodeType = NodeType.Param
                child.maxParams = numParams

                n.children = [child]
                n.wildChild = true
                n = child
                n.priority++
                numParams--

                // if the path doesn't end with the wildcard, then there
                // will be another non-wildcard subpath starting with '/'
                if (end < max) {
                    n.path = path[offset..end]
                    offset = end

                    child = Node<T>()
                    child.maxParams = numParams
                    child.priority = 1

                    n.children = [child]
                    n = child
                }
            } else { // catchAll
                if (end != max || numParams > 1) {
                    panic("catch-all routes are only allowed at the end of the path in path '" + fullPath + "'")
                }

                if (len(n.path) > 0 && n.path[len(n.path) - 1] == b'/') {
                    panic(
                        "catch-all conflicts with existing handler for the path segment root in path '" + fullPath + "'"
                    )
                }

                // currently fixed width 1 for '/'
                i--
                if (path[i] != b'/') {
                    panic("no / before catch-all in path '" + fullPath + "'")
                }

                n.path = path[offset..i]

                // first node: catchAll node with empty path
                var child = Node<T>()
                child.wildChild = true
                child.nodeType = NodeType.CatchAll
                child.maxParams = 1

                n.children = [child]
                n.indices = String.fromUtf8([path[i]])
                n = child
                n.priority++

                // second node: node holding the variable
                child = Node<T>()
                child.path = path[i..]
                child.nodeType = NodeType.CatchAll
                child.maxParams = 1
                child.handler = handler
                child.priority = 1

                n.children = [child]

                return
            }
        }

        // insert remaining path part and handler to the leaf
        n.path = path[offset..]
        n.handler = handler
    }

    public func getHandler(_path: String, valueSetter: ?RouterValueSetter): (?T, Bool) {
        var n = this
        var path = _path
        let handler = Box<?T>(None)
        let tsr = Box<Bool>(false)
        while (let Some(ret) <- getHandlerWalk(path, valueSetter, n, handler, tsr)) {
            (path, n) = (ret[0], ret[1])
        }
        (handler.value, tsr.value)
    }

    func getHandlerWalk(_path: String, valueSetter: ?RouterValueSetter, _n: Node<T>, handler: Box<?T>, tsr: Box<Bool>): ?(String, 
        Node<T>) {
        var path = _path
        var n = _n
        while (true) {
            if (len(path) > len(n.path)) {
                if (path[..len(n.path)] == n.path) {
                    path = path[len(n.path)..]
                    // If this node does not have a wildcard (param or catchAll)
                    // child,  we can just look up the next child node and continue
                    // to walk down the tree
                    if (!n.wildChild) {
                        let c = path[0]
                        for (i in 0..len(n.indices)) {
                            if (c == n.indices[i]) {
                                n = n.children[i]
                                return (path, n)
                            }
                        }

                        // Nothing found.
                        // We can recommend to redirect to the same URL without a
                        // trailing slash if a leaf exists for that path.
                        tsr.value = (path == "/" && n.handler.isSome())
                        return None
                    }

                    // handler wildcard child
                    n = n.children[0]
                    match (n.nodeType) {
                        case NodeType.Param =>
                            // find param end (either '/' or path end)
                            var end = 0
                            while (end < len(path) && path[end] != b'/') {
                                end++
                            }

                            // handler calls to Router.allowed method with nil context
                            if (let Some(valueSetter) <- valueSetter) {
                                valueSetter(n.path[1..], path[..end])
                            }

                            // we need to go deeper!
                            if (end < len(path)) {
                                if (len(n.children) > 0) {
                                    path = path[end..]
                                    n = n.children[0]
                                    return (path, n)
                                }

                                // ... but we can't
                                tsr.value = (len(path) == end + 1)
                                return None
                            }

                            handler.value = n.handler
                            if (handler.value.isSome()) {
                                return None
                            } else if (len(n.children) == 1) {
                                // No handler found. Check if a handler for this path + a
                                // trailing slash exists for TSR recommendation
                                n = n.children[0]
                                tsr.value = (n.path == "/" && n.handler.isSome())
                            }

                            return None

                        case NodeType.CatchAll =>
                            if (let Some(valueSetter) <- valueSetter) {
                                // save param value
                                valueSetter(n.path[2..], path)
                            }
                            handler.value = n.handler
                            return None

                        case _ => panic("invalid node type")
                    }
                }
            } else if (path == n.path) {
                // We should have reached the node containing the handler.
                // Check if this node has a handler registered.
                handler.value = n.handler
                if (handler.value.isSome()) {
                    return None
                }

                if (path == "/" && n.wildChild && n.nodeType != NodeType.Root) {
                    tsr.value = true
                    return None
                }

                // No handler found. Check if a handler for this path + a
                // trailing slash exists for trailing slash recommendation
                for (i in 0..len(n.indices)) {
                    if (n.indices[i] == b'/') {
                        n = n.children[i]
                        tsr.value = (len(n.path) == 1 && n.handler.isSome()) || (n.nodeType == NodeType.CatchAll &&
                            n.children[0].handler.isSome())
                        return None
                    }
                }

                return None
            }

            // Nothing found. We can recommend to redirect to the same URL with an
            // extra trailing slash if a leaf exists for that path
            tsr.value = (path == "/") || (len(n.path) == len(path) + 1 && n.path[len(path)] == b'/' && path == n.path[..len(
                    n.path) - 1] && n.handler.isSome())

            return None
        }
        None
    }
}
