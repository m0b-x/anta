/// [text] with every line ended the way the editor ends them. An imported file
/// is stored as it came, and the text the editor made of it is the same one.
String withEditorLineEndings(String text) => text.contains('\r')
    ? text.replaceAll('\r\n', '\n').replaceAll('\r', '\n')
    : text;

/// Whether [a] and [b] are one text, however their lines end.
bool isSameText(String a, String b) =>
    a == b || withEditorLineEndings(a) == withEditorLineEndings(b);
