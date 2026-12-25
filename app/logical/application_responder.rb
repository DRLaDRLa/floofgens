# frozen_string_literal: true

class ApplicationResponder < ActionController::Responder
  protected

  def display_errors
    return super unless format == :json
    controller.send(:render_validation_error, resource)
  end
end
