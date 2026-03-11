package opencj::http_router

enum NodeType <: ToString {
    | Static
    | Root
    | Param
    | CatchAll

    public operator func ==(that: NodeType): Bool {
        match ((this, that)) {
            case (Static, Static) => true
            case (Root, Root) => true
            case (Param, Param) => true
            case (CatchAll, CatchAll) => true
            case _ => false
        }
    }

    public operator func !=(that: NodeType): Bool {
        return !(this == that)
    }

    public func toString(): String {
        match (this) {
            case Static => "Static"
            case Root => "Root"
            case Param => "Param"
            case CatchAll => "CatchAll"
        }
    }
}

public type RouterValueSetter = (key: String, value: String) -> Unit
