import string

class MuninPlugin
  var name

  def init(name)
    self.name = name
  end

  def config()
    return '# not implemented'
  end

  def fetch()
    return '# not implemented'
  end
end

class MuninUptimePlugin: MuninPlugin
  def init()
    super(self).init('uptime')
  end

  def config()
    return
      'graph_title Uptime\n' +
      'graph_args --base 1000 -l 0\n' +
      'graph_scale no\n' +
      'graph_vlabel uptime in days\n' +
      'graph_category system\n' +
      'uptime.label uptime\n' +
      'uptime.min 0\n' +
      'uptime.draw AREA'
  end

  def fetch()
    var sec = tasmota.cmd('Status 11')['StatusSTS']['UptimeSec']
    var time = sec / 86400.0
    return f'uptime.value {time:.4f}'
  end
end

class MuninMemoryPlugin: MuninPlugin
  def init()
    super(self).init('memory')
  end

  def config()
    return
      'graph_args --base 1024 -l 0\n' +
      'graph_vlabel Bytes\n' +
      'graph_title Memory usage\n' +
      'graph_category system\n' +
      'graph_info This graph shows what the machine uses memory for.\n' +
      'graph_order free\n' +
      'free.label unused\n' +
      'free.draw STACK\n' +
      'free.info Free heap memory on ESP32.\n' +
      'free.colour COLOUR6'
  end

  def fetch()
    var free = tasmota.memory()['heap_free']
    return f'free.value {free}'
  end
end

class MuninWifiPlugin: MuninPlugin
  def init()
    super(self).init('wifi')
  end

  def config()
    return
      'graph_title WiFi Signal Strength\n' +
      'graph_args --base 1000\n' +
      'graph_vlabel dBm\n' +
      'graph_category network\n' +
      'rssi.label RSSI\n' +
      'rssi.draw LINE2\n' +
      'rssi.warning -82:\n' +
      'rssi.critical -90:'
  end

  def fetch()
    var wifi = tasmota.wifi()
    var rssi = wifi.find('rssi', 'U')
    return f'rssi.value {rssi}'
  end
end

class MuninRelayPlugin: MuninPlugin
  def init()
    super(self).init('relay')
  end

  def config()
    return
      'graph_title Relay State\n' +
      'graph_args --base 1000 --lower-limit 0 --upper-limit 1 --rigid\n' +
      'graph_vlabel State (0=OFF / 1=ON)\n' +
      'graph_category sensors\n' +
      'power1.label Relay 1\n' +
      'power1.draw AREA'
  end

  def fetch()
    var pwr = tasmota.get_power()
    var state = (size(pwr) > 0 && pwr[0]) ? 1 : 0
    return f'power1.value {state}'
  end
end

class MuninPowerPlugin: MuninPlugin
  def init()
    super(self).init('power')
  end

  def config()
    return
      'graph_title Active & Apparent Power\n' +
      'graph_args --base 1000 -l 0\n' +
      'graph_vlabel Watt / VA\n' +
      'graph_category sensors\n' +
      'active.label Active Power (W)\n' +
      'active.draw AREA\n' +
      'active.colour 00CC00\n' +
      'apparent.label Apparent Power (VA)\n' +
      'apparent.draw LINE2\n' +
      'apparent.colour 0066FF'
  end

  def fetch()
    import energy
    var act = energy.active_power != nil ? energy.active_power : 'U'
    var app = energy.apparent_power != nil ? energy.apparent_power : 'U'
    return f'active.value {act}\napparent.value {app}'
  end
end

class MuninEnergyPlugin: MuninPlugin
  def init()
    super(self).init('energy')
  end

  def config()
    return
      'graph_args --base 1000 -l 0\n' +
      'graph_vlabel Watts\n' +
      'graph_title Energy Consumption (Average Power)\n' +
      'graph_category sensors\n' +
      'graph_info Average power calculated from cumulative energy counter.\n' +
      'energy.label Energy\n' +
      'energy.type DERIVE\n' +
      'energy.min 0\n' +
      'energy.draw AREA\n' +
      'energy.info Wattseconds divided by measurement epoch length'
  end

  def fetch()
    import energy
    if energy.total == nil
      return 'energy.value U'
    end
    var ws = int(energy.total * 3600000.0)
    return f'energy.value {ws}'
  end
end

class MuninVoltagePlugin: MuninPlugin
  def init()
    super(self).init('voltage')
  end

  def config()
    return
      'graph_title Mains Voltage\n' +
      'graph_args --base 1000 --lower-limit 200 --upper-limit 255\n' +
      'graph_vlabel Volt\n' +
      'graph_category sensors\n' +
      'voltage.label Voltage\n' +
      'voltage.draw LINE2\n' +
      'voltage.warning 215:248\n' +
      'voltage.critical 207:253'
  end

  def fetch()
    import energy
    var v = energy.voltage != nil ? energy.voltage : 'U'
    return f'voltage.value {v}'
  end
end

class MuninCurrentPlugin: MuninPlugin
  def init()
    super(self).init('current')
  end

  def config()
    return
      'graph_title Mains Current\n' +
      'graph_args --base 1000 -l 0\n' +
      'graph_vlabel Ampere\n' +
      'graph_category sensors\n' +
      'current.label Current\n' +
      'current.draw LINE2\n' +
      'current.warning 0:15\n' +
      'current.critical 0:16'
  end

  def fetch()
    import energy
    var c = energy.current != nil ? energy.current : 'U'
    return f'current.value {c}'
  end
end

class MuninServerSession
  var hostname
  var socket
  var send_buffer
  var send_buffer_enqueue_disconnect
  var receive_buffer
  var receive_buffer_dirty
  var disconnect_timeout
  var plugins

  def init(socket, plugins)
    self.hostname = tasmota.cmd('status 5')['StatusNET']['Hostname']
    self.socket = socket
    self.send_buffer = f"# munin node at {self.hostname}\n"
    self.send_buffer_enqueue_disconnect = false
    self.receive_buffer = ""
    self.receive_buffer_dirty = false
    self.disconnect_timeout = tasmota.millis(1000 * 60)
    self.plugins = plugins
  end

  def process()
    if tasmota.time_reached(self.disconnect_timeout)
      return false
    end

    if size(self.receive_buffer) < 128 && self.socket.available()
      self.receive_buffer = self.receive_buffer + self.socket.read(128 - size(self.receive_buffer))
      self.receive_buffer_dirty = true
    end

    if !self.socket.connected()
      return false
    end

    if size(self.send_buffer)
      var send_buffer_parts = string.split(self.send_buffer, 1024)
      var bytes_sent = self.socket.write(send_buffer_parts[0])

      if bytes_sent == size(send_buffer_parts[0])
        self.send_buffer = send_buffer_parts[1]
      elif bytes_sent > 0
        self.send_buffer = string.split(self.send_buffer, bytes_sent)[1]
      end
    elif self.send_buffer_enqueue_disconnect
      return false
    elif self.receive_buffer_dirty
      if string.find(self.receive_buffer, '\n') == -1
        self.receive_buffer_dirty = false

        if size(self.receive_buffer) == 128
          self.send_buffer = '# missing end of command\n'
          self.send_buffer_enqueue_disconnect = true
        end
      else
        var receive_buffer_parts = string.split(self.receive_buffer, '\n', 1)
        var command = string.tr(receive_buffer_parts[0], '\r', '')
        var command_parts = string.split(command, ' ')

        self.receive_buffer = receive_buffer_parts[1]
        self.disconnect_timeout = tasmota.millis(1000 * 60)

        if command == 'nodes'
          self.send_buffer = self.hostname + '\n.\n'
        elif command == 'version'
          self.send_buffer = 'tasmota munin at ' + self.hostname + ' version 1.3\n'
        elif command == 'quit' || command == '.'
          return false
        elif command == 'list' || command == 'list ' + self.hostname
          var names = []
          for plugin: self.plugins
            names.push(plugin.name)
          end
          self.send_buffer = names.concat(' ') + '\n'
        elif command_parts[0] == 'config' && size(command_parts) > 1
          for plugin: self.plugins
            if plugin.name == command_parts[1]
              self.send_buffer = plugin.config() + '\n.\n'
              return true
            end
          end
          self.send_buffer = '# unknown service\n.\n'
        elif command_parts[0] == 'fetch' && size(command_parts) > 1
          for plugin: self.plugins
            if plugin.name == command_parts[1]
              self.send_buffer = plugin.fetch() + '\n.\n'
              return true
            end
          end
          self.send_buffer = '# unknown service\n.\n'
        else
          self.send_buffer = '# Unknown command: ' + command_parts[0] + '. Try list, nodes, config, fetch, version or quit\n'
        end
      end
    end

    return true
  end

  def shutdown()
    self.socket.close()
  end
end

class MuninServer
  var server
  var client
  var active
  var plugins

  def init()
    self.server = tcpserver(4949)
    self.client = nil
    self.active = true
    self.plugins = [MuninUptimePlugin(), MuninMemoryPlugin(), MuninWifiPlugin(), MuninRelayPlugin()]

    try
      import energy
      if energy.voltage != nil
        self.plugins.push(MuninPowerPlugin())
        self.plugins.push(MuninEnergyPlugin())
        self.plugins.push(MuninVoltagePlugin())
        self.plugins.push(MuninCurrentPlugin())
      end
    except .. as e, m
    end

    tasmota.add_driver(self)
  end

  def shutdown()
    if !self.active
      return
    end

    tasmota.remove_driver(self)

    self.server.close()
    self.server = nil

    if self.client != nil
      self.client.shutdown()
      self.client = nil
    end

    self.active = false
  end

  def every_250ms()
    if self.client != nil
      if !self.client.process()
        self.client.shutdown()
        self.client = nil
      end
    elif self.server.hasclient()
      self.client = MuninServerSession(self.server.accept(), self.plugins)
      self.client.process()
    end
  end
end

def restart_munin_server()
  if global.contains('munin_server') && global.munin_server != nil
    global.munin_server.shutdown()
  end
  global.munin_server = MuninServer()
end

tasmota.add_rule("Wifi#Connected", restart_munin_server)
if tasmota.wifi().find('up', false)
  restart_munin_server()
end
