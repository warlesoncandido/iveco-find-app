/// Referência a um Kit (id, Código Interno e nome).
class KitRefModel {
  final String id;
  final String codigoInterno;
  final String nome;

  KitRefModel({
    required this.id,
    required this.codigoInterno,
    required this.nome,
  });

  factory KitRefModel.fromJson(Map<String, dynamic> json) {
    return KitRefModel(
      id: json['id'] as String,
      codigoInterno: json['codigoInterno'] as String,
      nome: json['nome'] as String,
    );
  }

  /// `null` quando o campo vem ausente ou nulo.
  static KitRefModel? maybeFromJson(dynamic json) =>
      json is Map<String, dynamic> ? KitRefModel.fromJson(json) : null;
}
