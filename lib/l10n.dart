class L10n {
  final bool isAr;
  const L10n(this.isAr);

  String t(String ar, String en) => isAr ? ar : en;
}
