# frozen_string_literal: true

require 'spec_helper'

describe 'syslog-ng lifecycle' do
  platform 'debian', '12'
  step_into :syslog_ng_config, :syslog_ng_parser, :syslog_ng_template, :syslog_ng_service, :syslog_ng_package

  context 'with private configuration' do
    recipe do
      syslog_ng_config 'instance' do
        config_directory '/opt/log/config'
        directory_mode '0750'
        config_version '3.38'
        options 'use_dns' => false, 'create_dirs' => true
        preinclude %w(scl.conf scl.conf)
        log 'main' => { 'source' => 's_sys', 'destination' => 'd_mesg' }
      end
    end

    it { is_expected.to create_directory('/opt/log/config/conf.d').with(mode: '0750', recursive: true) }
    it 'writes the selected file with native switches and single log references' do
      expect(chef_run).to render_file('/opt/log/config/syslog-ng.conf').with_content { |text|
        expect(text).to include('use_dns(no);', 'create_dirs(yes);', 'source(s_sys);', 'destination(d_mesg);')
        expect(text.scan('@include "scl.conf"').size).to eq(1)
      }
    end
  end

  context 'on removal' do
    recipe do
      syslog_ng_config 'office' do
        config_file '/etc/office.conf'
        action :delete
      end
      syslog_ng_parser 'old' do
        action :delete
      end
      syslog_ng_template 'obsolete' do
        action :delete
      end
    end
    it { is_expected.to delete_file('/etc/office.conf') }
    it { is_expected.to delete_file('/etc/syslog-ng/parser.d/old.conf.disabled') }
    it { is_expected.to delete_file('/etc/syslog-ng/template.d/obsolete.conf') }
  end

  context 'with a custom validator' do
    recipe do
      syslog_ng_service 'instance' do
        binary_path '/opt/bin/syslog-ng'
        config_file '/srv/log service/main.conf'
        config_test_timeout 45
        action :test
      end
    end

    it 'validates the configured path without restarting' do
      allow(Mixlib::ShellOut).to receive(:new).and_call_original
      expect(Mixlib::ShellOut).to receive(:new).with('/opt/bin/syslog-ng', '-s', '-f', '/srv/log service/main.conf', timeout: 45)
                                               .and_return(double(run_command: double(error!: nil)))
      is_expected.not_to restart_service('syslog-ng')
    end
  end

  context 'with an empty selection' do
    recipe do
      syslog_ng_package 'all' do
        packages ['syslog-ng']
        packages_exclude ['syslog-ng']
      end
    end
    it { is_expected.not_to install_package('syslog-ng') }
  end
end
