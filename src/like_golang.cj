package opencj::http_router

func len<T>(a: Collection<T>): Int64 {
    a.size
}

func len(a: String): Int64 {
    a.size
}

func panic(msg: String): Unit {
    throw Exception(msg)
}
