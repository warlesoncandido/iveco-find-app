import 'package:iveco_find/src/shared/enums/inventory_status.dart';
import 'package:iveco_find/src/shared/models/ref_model.dart';

/// Cabeçalho do Inventário geral com as contagens (`Inventario` da API).
class InventorySummaryModel {
  final String id;
  final InventoryStatus status;
  final RefModel abertoPor;
  final DateTime abertoEm;

  /// Quem encerrou ou cancelou; `null` enquanto aberto.
  final RefModel? encerradoPor;
  final DateTime? encerradoEm;

  /// Itens da lista esperada, gravada na abertura.
  final int esperados;

  /// Marcados no Setor esperado.
  final int encontrados;

  /// Marcados em outro Setor.
  final int foraDoLugar;

  /// Não marcados: viram "não encontrado" no encerramento.
  final int pendentes;

  InventorySummaryModel({
    required this.id,
    required this.status,
    required this.abertoPor,
    required this.abertoEm,
    required this.encerradoPor,
    required this.encerradoEm,
    required this.esperados,
    required this.encontrados,
    required this.foraDoLugar,
    required this.pendentes,
  });

  /// Itens marcados, no lugar ou em outro Setor.
  int get conferidos => encontrados + foraDoLugar;

  /// Todos os itens: esperados e os de fora da lista (criados depois da abertura).
  int get total => conferidos + pendentes;

  bool get isOpen => status == InventoryStatus.aberto;

  /// Progresso da conferência (0 a 1); lista vazia conta como completa.
  double get progress => total == 0 ? 1 : conferidos / total;

  factory InventorySummaryModel.fromJson(Map<String, dynamic> json) {
    return InventorySummaryModel(
      id: json['id'] as String,
      status: InventoryStatus.fromValue(json['status'] as String),
      abertoPor: RefModel.fromJson(json['abertoPor']),
      abertoEm: DateTime.parse(json['abertoEm'] as String),
      encerradoPor: json['encerradoPor'] != null
          ? RefModel.fromJson(json['encerradoPor'])
          : null,
      encerradoEm: json['encerradoEm'] != null
          ? DateTime.parse(json['encerradoEm'] as String)
          : null,
      esperados: json['esperados'] as int,
      encontrados: json['encontrados'] as int,
      foraDoLugar: json['foraDoLugar'] as int,
      pendentes: json['pendentes'] as int,
    );
  }
}
