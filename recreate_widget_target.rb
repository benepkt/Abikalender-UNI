require 'xcodeproj'
puts "Loading project..."
project_path = "Abikalender.xcodeproj"
project = Xcodeproj::Project.open(project_path)
puts "Loaded... locating Abikalender..."
app_target = project.targets.find { |t| t.name == "Abikalender" }

if project.targets.any? { |t| t.name == "AbikalenderWidgetsExtension" }
    puts "Widget target already exists."
    exit 0
end

puts "Creating widget target..."
widget_target = project.new_target(:app_extension, "AbikalenderWidgetsExtension", :ios, "17.0")
puts "Created widget target."
project.save
puts "Successfully recreated AbikalenderWidgetsExtension"
