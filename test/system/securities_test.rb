require "application_system_test_case"

class SecuritiesTest < ApplicationSystemTestCase
  test "user can create and view a security" do
    visit root_path
    assert_text "Securities"

    click_on "New Security"
    fill_in "Symbol", with: "VOO"
    fill_in "Name", with: "Vanguard S&P 500 ETF"
    select "Etf", from: "Security type"
    fill_in "Exchange", with: "NYSEARCA"
    fill_in "Currency", with: "USD"
    check "Active?"

    click_on "Create Security"

    # Show page
    assert_text "VOO"
    assert_text "Vanguard S&P 500 ETF"
    assert_text "Etf"
    assert_text "USD"

    click_on "Back to list"
    assert_current_path securities_path
    assert_link "VOO"
  end
end


