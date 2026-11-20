#!/usr/bin/lua
-- usp.lua: USP controller (proto::local_controller) for cram tests.
--   usp.lua event   [options] <object> <event> [filter]
--   usp.lua operate [options] <object> <command> [key=value ...]
-- Options:
--   -s, --socket obuspa|pwhm|<path>  USP agent socket (default: obuspa)
--   -t, --timeout <seconds>          wait limit for the event (default: 30)
--       --then <shell command>       event only: run it once subscribed
--       --ready <file>               event only: create <file> once subscribed
-- Exit codes: 0 ok, 1 failure, 2 usage, 124 timeout.
-- Uses a fixed controller endpoint; run serially with other local-controller tools.

local SOCKETS = {
  obuspa = '/var/run/usp/broker_agent_path', -- obuspa USP broker
  pwhm = '/var/run/pwhm_usp.sock',           -- pwhm's own USP agent
}
local FLAGS = { ['-s'] = 'socket', ['--socket'] = 'socket',
                ['-t'] = 'timeout', ['--timeout'] = 'timeout', ['--then'] = 'then',
                ['--ready'] = 'ready' }

local function die(code, msg)
  io.stdout:flush()
  io.stderr:write('usp.lua: ' .. msg .. '\n')
  os.exit(code)
end

local opt, pos, i = { socket = 'obuspa', timeout = '30' }, {}, 1
while i <= #arg do
  local key = FLAGS[arg[i]]
  if key then
    i = i + 1
    opt[key] = arg[i] or die(2, 'missing value for ' .. arg[i - 1])
  elseif arg[i]:sub(1, 1) == '-' then
    die(2, 'unknown option ' .. arg[i])
  else
    pos[#pos + 1] = arg[i]
  end
  i = i + 1
end

local mode, object, name = pos[1], pos[2], pos[3]
if (mode ~= 'event' and mode ~= 'operate') or not name then
  die(2, 'usage: usp.lua event|operate [-s obuspa|pwhm|<path>] [-t <s>] ' ..
         '[--then <cmd>] [--ready <file>] <object> <event>|<command> [filter | key=value ...]')
end
local timeout = tonumber(opt.timeout)
if not timeout or timeout < 1 or timeout % 1 ~= 0 then
  die(2, 'timeout must be whole seconds, 1 or more')
end
local path = SOCKETS[opt.socket] or
             (opt.socket:find('/', 1, true) and opt.socket:gsub('^usp:', ''))
if not path then die(2, 'unknown socket ' .. opt.socket .. ' (obuspa, pwhm or a path)') end

local filter, input = '', {}
if mode == 'event' then
  filter = pos[4] or ''
else
  if opt['then'] or opt.ready then die(2, '--then and --ready are for event only') end
  if object:sub(-1) ~= '.' then object = object .. '.' end
  for j = 4, #pos do
    local k, v = pos[j]:match('^([^=]+)=(.*)$')
    if not k then die(2, 'expected key=value, got ' .. pos[j]) end
    input[k] = tonumber(v) or v
  end
end

local lamx = require 'lamx'
local sub_path -- Device.LocalAgent.Subscription row to delete on every exit path
local function cleanup()
  io.stdout:flush()
  if sub_path then pcall(lamx.bus.del, sub_path) end
  pcall(lamx.backend.remove, 'usp')
end
local function try(what, fn, ...)
  local r = { pcall(fn, ...) }
  if not r[1] then
    cleanup()
    die(1, what .. ' failed: ' .. tostring(r[2]))
  end
  return r[2]
end

try('load USP backend', lamx.backend.load, '/usr/bin/mods/usp/mod-amxb-usp.so')
try('configure USP backend', lamx.backend.push_config,
    { usp = { EndpointID = 'proto::local_controller' } })
try('connect to ' .. path, lamx.bus.open, 'usp:' .. path)
local el = try('create event loop', lamx.eventloop.new)
local matched, failed = false, false

local function on_event(event, data)
  if matched then return end
  if mode == 'event' then
    if event ~= name then return end
    print('Event ' .. event)
    io.stdout:flush() -- table.dump writes to fd 1, not through stdio
    table.dump(data)
  else
    if event ~= 'OperationComplete' or data.cmd_name ~= name .. '()' then return end
    local out, keys = data.output_args, {}
    if type(data.cmd_failure) == 'table' then
      failed = object .. name .. '() failed: ' ..
               tostring(data.cmd_failure.err_msg) .. ' (err_code ' ..
               tostring(data.cmd_failure.err_code) .. ')'
    elseif type(out) ~= 'table' or next(out) == nil then
      failed = object .. name .. '() completed with missing or empty output_args'
      io.stdout:flush()
      table.dump(data)
    else
      for k in pairs(out) do keys[#keys + 1] = k end
      table.sort(keys)
      for _, k in ipairs(keys) do print(k .. '=' .. tostring(out[k])) end
    end
  end
  io.stdout:flush()
  matched = true
  el:stop()
end

-- keep the reference: the subscription is dropped when it is collected
local sub = try('subscribe to ' .. object, lamx.bus.subscribe, object, on_event, filter)
local function on_ready()
  if mode == 'operate' then
    sub_path = 'Device.LocalAgent.Subscription.[ID=="cram-opcomplete-' .. name .. '"].'
    pcall(lamx.bus.del, sub_path) -- leftover of a SIGKILLed run
    try('add OperationComplete subscription', lamx.bus.add, 'Device.LocalAgent.Subscription.', {
      ID = 'cram-opcomplete-' .. name,
      NotifType = 'OperationComplete',
      ReferenceList = object .. name .. '()',
      Enable = true,
    })
    try('call ' .. object .. name .. '()', lamx.bus.call, object, name, input)
  else
    if opt.ready then
      local f, err = io.open(opt.ready, 'w')
      if not f then cleanup(); die(1, 'cannot create ' .. opt.ready .. ': ' .. tostring(err)) end
      f:close()
    end
    if opt['then'] then
      local rc = os.execute(opt['then'])
      if rc ~= 0 and rc ~= true then
        cleanup()
        die(1, '--then command failed: ' .. opt['then'])
      end
    end
  end
end

-- lua-amx 0.12 creates subscriptions through a deferred call. Queue the action
-- after that setup, rather than invoking a fast command before the listener exists.
try('wait for ' .. object, lamx.bus.wait_for, object, on_ready)

-- el:start(seconds) stops the loop by itself; SIGINT and SIGTERM stop it too
local t0 = os.time()
if not matched then try('wait for notification', el.start, el, timeout) end
cleanup()
if failed then die(1, failed) end
if not matched then
  if os.time() - t0 < timeout then die(1, 'interrupted by a signal') end
  die(124, 'timeout: no ' .. (mode == 'event' and name or 'OperationComplete') ..
           ' from ' .. object .. ' within ' .. timeout .. ' s')
end
