/// Something the user should know, shown where it happened: in the server's row, or in the header.
struct Notice: Equatable {
    var server: String?
    let text: String
}
