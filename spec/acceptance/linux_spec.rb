# frozen_string_literal: true

# run a test task
require 'spec_helper_acceptance'

windows = os[:family] == 'windows'

describe 'linux package task', unless: windows do
  describe 'install action' do
    it 'installs rsyslog' do
      apply_manifest("package { 'rsyslog': ensure => absent, }")
      result = run_bolt_task('package::linux', 'action' => 'install', 'name' => 'rsyslog')
      expect(result.exit_code).to eq(0)
      expect(result['result']).to include('status' => 'installed')
      expect(result['result']).to include('version')
    end

    it 'errors gracefully when bogus package requested' do
      result = run_bolt_task('package::linux', { 'action' => 'install', 'name' => 'foo' }, expect_failures: true)
      # older EL platforms may report that the bogus package is uninstalled,
      if result['result']['status'] == 'failure'
        expect(result['result']).to include('status' => 'failure')
        expect(result['result']['_error']).to include('msg')
        expect(result['result']['_error']).to include('kind' => 'bash-error')
        expect(result['result']['_error']).to include('details')
      elsif ['success', 'uninstalled'].include?(result['result']['status'])
        expect(result['result']).to include('status' => 'uninstalled')
      else
        raise "Unexpected result: #{result}"
      end
    end
  end

  describe 'status action' do
    it 'status rsyslog' do
      apply_manifest("package { 'rsyslog': ensure => present, }")
      result = run_bolt_task('package::linux', 'action' => 'status', 'name' => 'rsyslog')
      expect(result.exit_code).to eq(0)
      expect(result['result']).to include('status' => 'installed')
      expect(result['result']).to include('version')
    end
  end

  describe 'uninstall action' do
    it 'uninstall rsyslog' do
      apply_manifest("package { 'rsyslog': ensure => present, }")
      result = run_bolt_task('package::linux', 'action' => 'uninstall', 'name' => 'rsyslog')
      expect(result.exit_code).to eq(0)
      expect(result['result']).to include('status' => %r{not install|deinstall|uninstall})
    end
  end

  describe 'upgrade' do
    it 'upgrade rsyslog' do
      apply_manifest("package { 'rsyslog': ensure => present, }")
      result = run_bolt_task('package::linux', 'action' => 'upgrade', 'name' => 'rsyslog')
      expect(result.exit_code).to eq(0)
      expect(result['result']).to include('old_version')
      expect(result['result']).to include('version')
    end
  end

  describe 'NAME.ARCH package names', if: os[:family] == 'redhat' do
    let(:name_arch) { "rsyslog.#{os[:arch]}" }

    def rpm_version
      run_shell("rpm -q --queryformat '%{VERSION}-%{RELEASE}' rsyslog").stdout
    end

    def installed?
      run_shell('rpm -q rsyslog', expect_failures: true).exit_code.zero?
    end

    before(:each) { apply_manifest("package { 'rsyslog': ensure => present, }") }

    it 'status' do
      result = run_bolt_task('package::linux', 'action' => 'status', 'name' => name_arch)
      expect(result['result']).to include('status' => 'installed', 'version' => rpm_version)
    end

    it 'upgrade' do
      old_version = rpm_version
      result = run_bolt_task('package::linux', 'action' => 'upgrade', 'name' => name_arch)
      expect(result['result']).to include('old_version' => old_version, 'version' => rpm_version)
    end

    it 'upgrade with version' do
      pinned = rpm_version
      result = run_bolt_task('package::linux', 'action' => 'upgrade', 'name' => name_arch, 'version' => pinned)
      expect(result['result']).to include('old_version' => pinned, 'version' => pinned)
    end

    it 'uninstall and install' do
      result = run_bolt_task('package::linux', 'action' => 'uninstall', 'name' => name_arch)
      expect(result['result']).to include('status' => 'uninstalled')
      expect(installed?).to be(false)

      result = run_bolt_task('package::linux', 'action' => 'install', 'name' => name_arch)
      expect(result['result']).to include('status' => 'installed', 'version' => rpm_version)
    end

    it 'uninstall and install with version' do
      pinned = rpm_version
      result = run_bolt_task('package::linux', 'action' => 'uninstall', 'name' => name_arch, 'version' => pinned)
      expect(result['result']).to include('status' => 'uninstalled')
      expect(installed?).to be(false)

      result = run_bolt_task('package::linux', 'action' => 'install', 'name' => name_arch, 'version' => pinned)
      expect(result['result']).to include('status' => 'installed', 'version' => pinned)
    end
  end
end
