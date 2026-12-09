class Failure {
  String? message;
  String? code;

  /// País do recurso, quando ele é de outro país (extensão `pais` do
  /// problem+json, ex.: `422 ATIVO_DE_OUTRO_PAIS`).
  String? pais;

  Failure({required this.message, this.code, this.pais});
}
