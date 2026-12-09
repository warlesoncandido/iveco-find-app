class SupplierParams {
  String name;

  /// Documento fiscal sem máscara.
  String documentoFiscal;
  String phone;

  bool? active;

  SupplierParams({
    required this.name,
    required this.documentoFiscal,
    required this.phone,
    this.active,
  });

  Map<String, dynamic> toJson() {
    final data = <String, dynamic>{};
    data.addAll({
      'razaoSocial': name,
      'documentoFiscal': documentoFiscal,
      'contato': phone,
    });
    if (active != null) {
      data.addAll({'ativo': active});
    }
    return data;
  }
}
