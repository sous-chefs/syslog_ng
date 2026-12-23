#
# Cookbook:: syslog_ng
# Resource:: service
#
# Copyright:: Ben Hughes <bmhughes@bmhughes.co.uk>
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the spcific language governing prmissions and
# limitations under the License.

unified_mode true
default_action :start

include SyslogNg::Cookbook::GeneralHelpers

property :service_name, String,
          default: lazy { default_syslog_ng_service_name },
          description: 'The service name to perform actions upon'

property :config_file, String,
          default: lazy { "#{syslog_ng_config_dir}/syslog-ng.conf" },
          description: 'The path to the Syslog-NG server configuration on disk'

property :config_test, [true, false],
          default: true,
          description: 'Perform a configuration file test before performing service action'

property :config_test_fail_action, Symbol,
          equal_to: %i(raise log),
          default: :raise,
          description: 'Action to perform upon configuration test failure.'

property :binary_path, String, default: lazy { syslog_ng_binary }
property :config_test_timeout, Integer, callbacks: { 'must be positive' => proc(&:positive?) }

action_class do
  def valid_configuration?
    options = { timeout: new_resource.config_test_timeout }.compact
    cmd = Mixlib::ShellOut.new(new_resource.binary_path, '-s', '-f', new_resource.config_file, **options)
    cmd.run_command.error!
    true
  rescue Mixlib::ShellOut::ShellCommandFailed, Mixlib::ShellOut::CommandTimeout => e
    message = "Configuration test failed, #{new_resource.service_name} action aborted! #{e.message}"
    raise message if new_resource.config_test_fail_action == :raise
    Chef::Log.error(message)
    false
  end
end

action :test do
  valid_configuration?
end

%i(start stop restart reload enable disable).each do |operation|
  action operation do
    next if %i(start restart reload).include?(operation) && new_resource.config_test && !valid_configuration?

    declare_resource(:service, new_resource.service_name.delete_suffix('.service')) { action(operation) }
  end
end
