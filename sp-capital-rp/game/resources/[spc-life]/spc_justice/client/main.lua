-- Cliente da justiça v1: janela para aceitar a fiança. Spec: specs/justica.md
lib.callback.register('spc_justice:confirmBail', function(cents, secs)
    local closed = false
    SetTimeout((secs or 30) * 1000, function() if not closed then lib.closeAlertDialog() end end)
    local r = lib.alertDialog({
        header = 'Fiança',
        content = ('O juiz ofereceu fiança de **R$ %d**. Pagar do banco e responder em liberdade?'):format(cents // 100),
        centered = true, cancel = true, labels = { confirm = 'Pagar', cancel = 'Recusar' },
    })
    closed = true
    return r == 'confirm'
end)
