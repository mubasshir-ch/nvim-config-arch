return {
    on_attach = function(client)
        -- Let basedpyright handle hover documentation
        client.server_capabilities.hoverProvider = false
    end,
}
