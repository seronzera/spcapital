-- Dinheiro em espécie em circulação (centavos): saques menos depósitos, gastos e perdas
SELECT COALESCE(SUM(amount), 0) AS especie_em_circulacao_centavos
FROM ledger_entries
WHERE system_account = 'CASH_VAULT';
