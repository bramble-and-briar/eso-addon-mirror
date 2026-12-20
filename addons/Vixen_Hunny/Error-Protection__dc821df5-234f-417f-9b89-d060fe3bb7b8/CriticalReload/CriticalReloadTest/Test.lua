-- Only called by Critical Reload's "disable" test. The error has to come from
-- this addon's own file so that it is identified as the cause.
function CriticalReloadTest_RaiseError()
    error("CRTEST disable: stack overflow")
end
