import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/providers/app_providers.dart';
import '../models/transaction.dart';
import '../repositories/transaction_repository.dart';

final transactionRepositoryProvider = Provider<TransactionRepository>((ref) {
  return TransactionRepository(ref.watch(appDatabaseProvider));
});

final transactionByIdProvider = FutureProvider.autoDispose
    .family<Transaction?, String>((ref, id) {
      return ref.watch(transactionRepositoryProvider).getById(id);
    });
