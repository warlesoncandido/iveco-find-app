import 'package:iveco_find/src/shared/enums/inventory_status.dart';
import 'package:iveco_find/src/shared/models/ref_model.dart';

/// Cabeçalho do Inventário com as contagens (`Inventario` da API).
class InventorySummaryModel {
  final String id;
  final RefModel localidade;
  final InventoryStatus status;
  final RefModel abertoPor;
  final DateTime abertoEm;

  /// Quem encerrou ou cancelou; `null` enquanto aberto.
  final RefModel? encerradoPor;
  final DateTime? encerradoEm;

  /// Itens da lista esperada, gravada na abertura.
  final int esperados;

  /// Esperados já marcados (sem os de fora do lugar).
  final int marcados;

  /// Adicionados como encontrados fora do lugar.
  final int foraDoLugar;

  InventorySummaryModel({
    required this.id,
    required this.localidade,
    required this.status,
    required this.abertoPor,
    required this.abertoEm,
    required this.encerradoPor,
    required this.encerradoEm,
    required this.esperados,
    required this.marcados,
    required this.foraDoLugar,
  });

  /// Esperados ainda não marcados: viram "não encontrado" no encerramento.
  int get pendentes => esperados - marcados;

  bool get isOpen => status == InventoryStatus.aberto;

  /// Progresso da conferência (0 a 1); lista vazia conta como completa.
  double get progress => esperados == 0 ? 1 : marcados / esperados;

  factory InventorySummaryModel.fromJson(Map<String, dynamic> json) {
    return InventorySummaryModel(
      id: json['id'] as String,
      localidade: RefModel.fromJson(json['localidade']),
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
      marcados: json['marcados'] as int,
      foraDoLugar: json['foraDoLugar'] as int,
    );
  }
}
