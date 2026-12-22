require "test_helper"

class CsvExportTest < ActiveSupport::TestCase
  test "cells that would run as a formula get an apostrophe" do
    [ "=1+1", "+cmd", "-2+3", "@SUM(A1)", "\t=1" ].each { assert_equal "'#{it}", CsvExport.safe(it) }
  end

  test "names, numbers and phone numbers are left alone" do
    [ "Sam", "+27821234567", "-12.50", -5, nil, true ].each { assert_equal [ it ], [ CsvExport.safe(it) ] }
  end

  test "no other code writes a download with CSV directly" do
    files = Dir[Rails.root.join("app/**/*.rb")].select { File.read(it).include?("CSV.generate") }.map { File.basename(it) }
    assert_equal %w[ csv_export.rb reader.rb ], files.sort, "use CsvExport.generate (reader.rb writes our own template)"
  end
end
