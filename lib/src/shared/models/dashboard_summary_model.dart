import 'package:iveco_find/src/shared/enums/active_status.dart';

/// Resposta de `GET /api/v1/dashboard/resumo`.
class DashboardSummaryModel {
  /// Ativos contados (DISPONIVEL + EM_USO + EM_MANUTENCAO; sem BAIXADO).
  final int total;

  /// Os 4 Status sempre presentes (inclusive BAIXADO e zeros).
  final Map<ActiveStatus, int> byStatus;

  /// Até 5 Tipos, quantidade desc.
  final List<TypeCountModel> byType;

  /// Valor patrimonial: um total por moeda, na ordem da API (BRL, ARS, USD).
  /// Vazio quando nenhum Ativo tem valor. Moedas nunca são somadas.
  final List<CurrencyTotalModel> totalsByCurrency;
  final int withoutValue;

  DashboardSummaryModel({
    required this.total,
    required this.byStatus,
    required this.byType,
    required this.totalsByCurrency,
    required this.withoutValue,
  });

  int get inUse => byStatus[ActiveStatus.emUso] ?? 0;

  factory DashboardSummaryModel.fromJson(Map<String, dynamic> json) {
    final status = json['porStatus'] as Map<String, dynamic>;
    final valor = json['valor'] as Map<String, dynamic>;
    return DashboardSummaryModel(
      total: json['total'] as int,
      byStatus: {
        for (final s in ActiveStatus.values) s: (status[s.value] as int?) ?? 0,
      },
      byType: (json['porTipo'] as List)
          .map((e) => TypeCountModel.fromJson(e as Map<String, dynamic>))
          .toList(),
      totalsByCurrency: ((valor['porMoeda'] as List?) ?? const [])
          .map((e) => CurrencyTotalModel.fromJson(e as Map<String, dynamic>))
          .toList(),
      withoutValue: valor['ativosSemValor'] as int,
    );
  }
}

/// Total do valor patrimonial numa moeda (`valor.porMoeda[]`).
class CurrencyTotalModel {
  final String moeda;

  /// String decimal da API com 2 casas ("1234.50").
  final String total;

  CurrencyTotalModel({required this.moeda, required this.total});

  factory CurrencyTotalModel.fromJson(Map<String, dynamic> json) =>
      CurrencyTotalModel(
        moeda: json['moeda'] as String,
        total: json['total'] as String,
      );
}

class TypeCountModel {
  final String id;
  final String nome;
  final int quantidade;

  TypeCountModel({
    required this.id,
    required this.nome,
    required this.quantidade,
  });

  factory TypeCountModel.fromJson(Map<String, dynamic> json) {
    final tipo = json['tipoAtivo'] as Map<String, dynamic>;
    return TypeCountModel(
      id: tipo['id'] as String,
      nome: tipo['nome'] as String,
      quantidade: json['quantidade'] as int,
    );
  }
}
