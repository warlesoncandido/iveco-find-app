/// País da operação, como vem de `GET /api/v1/paises`. O app não fixa nome,
/// moeda nem documento no código: tudo vem da API.
class PaisModel {
  /// Valor do cabeçalho `X-Pais` (`BR`, `AR`).
  final String codigo;
  final String nome;
  final String moedaPadrao;
  final String documentoFiscal;

  const PaisModel({
    required this.codigo,
    required this.nome,
    required this.moedaPadrao,
    required this.documentoFiscal,
  });

  factory PaisModel.fromJson(Map<String, dynamic> json) => PaisModel(
    codigo: json['codigo'] as String,
    nome: json['nome'] as String,
    moedaPadrao: json['moedaPadrao'] as String? ?? '',
    documentoFiscal: json['documentoFiscal'] as String? ?? '',
  );

  @override
  bool operator ==(Object other) =>
      other is PaisModel &&
      other.codigo == codigo &&
      other.nome == nome &&
      other.moedaPadrao == moedaPadrao &&
      other.documentoFiscal == documentoFiscal;

  @override
  int get hashCode => Object.hash(codigo, nome, moedaPadrao, documentoFiscal);
}
